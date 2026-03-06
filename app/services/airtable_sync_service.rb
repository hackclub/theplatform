class AirtableSyncService
  SYNC_LOCK_KEY   = "airtable_sync_lock"
  SYNC_STATUS_KEY = "airtable_sync_status"

  STATUS_TO_AT   = { "unclaimed" => "Unclaimed", "pending" => "Pending", "claimed" => "Claimed" }.freeze
  STATUS_FROM_AT = STATUS_TO_AT.invert.freeze

  SyncResult = Struct.new(:counts, :errors, keyword_init: true)

  def sync_all
    return :locked if locked?

    result = nil
    started_at = Time.current
    Rails.cache.write(SYNC_STATUS_KEY, { state: :running, started_at: started_at }, expires_in: 1.hour)

    acquire_lock do
      counts = { created: 0, updated: 0 }
      errors = []

      begin
        PaperTrail.request(whodunnit: "Airtable Sync") do
          sync_houses(counts, errors)
          sync_teams(counts, errors)
          sync_users(counts, errors)
          sync_challenges(counts, errors)
          sync_zones(counts, errors)
        end

        Rails.cache.write(SYNC_STATUS_KEY, {
          state: :completed,
          started_at: started_at,
          finished_at: Time.current,
          counts: counts,
          errors: errors
        }, expires_in: 1.hour)

        result = SyncResult.new(counts: counts, errors: errors)
      rescue => e
        Rails.cache.write(SYNC_STATUS_KEY, {
          state: :failed,
          started_at: started_at,
          finished_at: Time.current,
          error: e.message
        }, expires_in: 1.hour)
        raise
      end
    end

    result
  end

  private

  def locked?
    Rails.cache.exist?(SYNC_LOCK_KEY)
  end

  def acquire_lock
    Rails.cache.write(SYNC_LOCK_KEY, true, expires_in: 10.minutes)
    yield
  ensure
    Rails.cache.delete(SYNC_LOCK_KEY)
  end

  # Bypasses airctiverecord's `rescue StandardError => false` wrapper so the
  # actual Airtable API error message surfaces instead of "Failed to save record".
  def airtable_save!(record)
    raise record.errors.full_messages.join(", ") unless record.valid?
    record.last_synced_at = Time.current.iso8601
    record._save
  end

  def airtable_wins?(db_rec, at_rec)
    return true if db_rec.last_synced_at.nil?
    at_modified = at_rec.try(:last_modified_time)
    return false if at_modified.nil?
    Time.parse(at_modified.to_s) > db_rec.last_synced_at
  end

  def sync_houses(counts, errors)
    at_houses = AirtableHouse.all

    at_houses.each do |at_house|
      next if at_house.id.blank? || at_house.name.blank?

      begin
        db_house = House.find_by(airtable_id: at_house.id) ||
                   (at_house.db_id.present? ? House.find_by(id: at_house.db_id) : nil) ||
                   House.find_by(name: at_house.name)

        if db_house.nil?
          db_house = House.create!(name: at_house.name, airtable_id: at_house.id, last_synced_at: Time.current)
          at_house.db_id = db_house.id.to_s
          airtable_save!(at_house)
          counts[:created] += 1
        elsif airtable_wins?(db_house, at_house)
          db_house.update!(name: at_house.name, airtable_id: at_house.id, last_synced_at: Time.current)
          at_house.db_id = db_house.id.to_s
          airtable_save!(at_house)
          counts[:updated] += 1
        else
          at_house.name = db_house.name
          at_house.db_id = db_house.id.to_s
          airtable_save!(at_house)
          db_house.update_column(:last_synced_at, Time.current)
          counts[:updated] += 1
        end
      rescue => e
        errors << "House AT##{at_house.id}: #{e.message}"
      end
    end

    House.where(airtable_id: nil).each do |db_house|
      begin
        at_house = AirtableHouse.new(name: db_house.name, db_id: db_house.id.to_s)
        airtable_save!(at_house)
        db_house.update!(airtable_id: at_house.id, last_synced_at: Time.current)
        counts[:created] += 1
      rescue => e
        errors << "House DB##{db_house.id}: #{e.message}"
      end
    end
  end

  def sync_teams(counts, errors)
    at_teams = AirtableTeam.all

    house_at_to_db = House.where.not(airtable_id: nil).index_by(&:airtable_id)
    house_db_to_at = House.where.not(airtable_id: nil).each_with_object({}) { |h, m| m[h.id] = h.airtable_id }

    at_teams.each do |at_team|
      next if at_team.id.blank? || at_team.number.blank?

      begin
        at_house_id = Array(at_team.house).first
        db_house = at_house_id ? house_at_to_db[at_house_id] : nil

        db_team = Team.find_by(airtable_id: at_team.id) ||
                  (at_team.db_id.present? ? Team.find_by(id: at_team.db_id) : nil) ||
                  (db_house ? Team.find_by(house_id: db_house.id, number: at_team.number) : nil)

        if db_team.nil?
          unless db_house
            errors << "Team AT##{at_team.id}: no matching DB house (at_house_id=#{at_house_id})"
            next
          end
          db_team = Team.create!(house: db_house, number: at_team.number, airtable_id: at_team.id, last_synced_at: Time.current)
          at_team.db_id = db_team.id.to_s
          airtable_save!(at_team)
          counts[:created] += 1
        elsif airtable_wins?(db_team, at_team)
          attrs = { airtable_id: at_team.id, number: at_team.number, last_synced_at: Time.current }
          attrs[:house] = db_house if db_house
          db_team.update!(attrs)
          at_team.db_id = db_team.id.to_s
          airtable_save!(at_team)
          counts[:updated] += 1
        else
          at_house_rec_id = house_db_to_at[db_team.house_id]
          at_team.number = db_team.number
          at_team.house = [ at_house_rec_id ] if at_house_rec_id
          at_team.db_id = db_team.id.to_s
          airtable_save!(at_team)
          db_team.update_column(:last_synced_at, Time.current)
          counts[:updated] += 1
        end
      rescue => e
        errors << "Team AT##{at_team.id}: #{e.message}"
      end
    end

    house_db_to_at = House.where.not(airtable_id: nil).each_with_object({}) { |h, m| m[h.id] = h.airtable_id }
    Team.where(airtable_id: nil).each do |db_team|
      begin
        at_house_id = house_db_to_at[db_team.house_id]
        at_attrs = { number: db_team.number, db_id: db_team.id.to_s }
        at_attrs[:house] = [ at_house_id ] if at_house_id
        at_team = AirtableTeam.new(**at_attrs)
        airtable_save!(at_team)
        db_team.update!(airtable_id: at_team.id, last_synced_at: Time.current)
        counts[:created] += 1
      rescue => e
        errors << "Team DB##{db_team.id}: #{e.message}"
      end
    end
  end

  def sync_users(counts, errors)
    at_users = AirtableUser.all

    team_at_to_db = Team.where.not(airtable_id: nil).index_by(&:airtable_id)
    team_db_to_at = Team.where.not(airtable_id: nil).each_with_object({}) { |t, m| m[t.id] = t.airtable_id }

    at_users.each do |at_user|
      next if at_user.id.blank? || at_user.email.blank?

      begin
        db_user = User.find_by(airtable_id: at_user.id) ||
                  (at_user.db_id.present? ? User.find_by(id: at_user.db_id) : nil) ||
                  User.find_by(email: at_user.email)

        if db_user.nil?
          Rails.logger.info "[AirtableSyncService] AT user #{at_user.email} not in DB (must sign in via OAuth first)"
          next
        end

        if airtable_wins?(db_user, at_user)
          at_team_rec_id = Array(at_user.team).first
          db_team = at_team_rec_id ? team_at_to_db[at_team_rec_id] : nil
          db_user.update!(airtable_id: at_user.id, last_synced_at: Time.current, team: db_team)
          at_user.db_id = db_user.id.to_s
          airtable_save!(at_user)
          counts[:updated] += 1
        else
          at_user.db_id = db_user.id.to_s
          at_team_rec_id = team_db_to_at[db_user.team_id]
          at_user.team = at_team_rec_id ? [ at_team_rec_id ] : []
          airtable_save!(at_user)
          db_user.update_column(:last_synced_at, Time.current)
          counts[:updated] += 1
        end
      rescue => e
        errors << "User AT##{at_user.id}: #{e.message}"
      end
    end

    User.where(airtable_id: nil).each do |db_user|
      begin
        at_user = AirtableUser.find_by(email: db_user.email)
        if at_user
          at_team_rec_id = team_db_to_at[db_user.team_id]
          at_user.db_id = db_user.id.to_s
          at_user.team = at_team_rec_id ? [ at_team_rec_id ] : []
          db_user.update!(airtable_id: at_user.id, last_synced_at: Time.current)
          airtable_save!(at_user)
          counts[:updated] += 1
        end
      rescue => e
        errors << "User DB##{db_user.id}: #{e.message}"
      end
    end
  end

  def sync_challenges(counts, errors)
    at_challenges = AirtableChallenge.all

    user_at_to_db = User.where.not(airtable_id: nil).index_by(&:airtable_id)
    user_db_to_at = User.where.not(airtable_id: nil).each_with_object({}) { |u, m| m[u.id] = u.airtable_id }

    at_challenges.each do |at_challenge|
      next if at_challenge.id.blank? || at_challenge.title.blank?

      begin
        db_challenge = Challenge.find_by(airtable_id: at_challenge.id) ||
                       (at_challenge.db_id.present? ? Challenge.find_by(id: at_challenge.db_id) : nil) ||
                       Challenge.find_by(title: at_challenge.title)

        if db_challenge.nil?
          attrs = {
            title: at_challenge.title,
            description: at_challenge.description,
            points: at_challenge.points.to_i,
            airtable_id: at_challenge.id,
            last_synced_at: Time.current
          }
          db_challenge = Challenge.create!(attrs)
          at_challenge.db_id = db_challenge.id.to_s
          airtable_save!(at_challenge)
          counts[:created] += 1
        elsif airtable_wins?(db_challenge, at_challenge)
          attrs = {
            title: at_challenge.title,
            description: at_challenge.description,
            points: at_challenge.points.to_i,
            airtable_id: at_challenge.id,
            last_synced_at: Time.current
          }
          db_challenge.update!(attrs)
          at_challenge.db_id = db_challenge.id.to_s
          airtable_save!(at_challenge)
          counts[:updated] += 1
        else
          at_challenge.title = db_challenge.title
          at_challenge.description = db_challenge.description
          at_challenge.points = db_challenge.points
          at_challenge.db_id = db_challenge.id.to_s
          airtable_save!(at_challenge)
          db_challenge.update_column(:last_synced_at, Time.current)
          counts[:updated] += 1
        end
      rescue => e
        errors << "Challenge AT##{at_challenge.id}: #{e.message}"
      end
    end

    Challenge.where(airtable_id: nil).each do |db_challenge|
      begin
        at_attrs = {
          title: db_challenge.title,
          description: db_challenge.description,
          points: db_challenge.points,
          db_id: db_challenge.id.to_s
        }
        at_challenge = AirtableChallenge.new(**at_attrs)
        airtable_save!(at_challenge)
        db_challenge.update!(airtable_id: at_challenge.id, last_synced_at: Time.current)
        counts[:created] += 1
      rescue => e
        errors << "Challenge DB##{db_challenge.id}: #{e.message}"
      end
    end
  end

  def sync_zones(counts, errors)
    at_zones = AirtableZone.all

    challenge_at_to_db = Challenge.where.not(airtable_id: nil).index_by(&:airtable_id)
    challenge_db_to_at = Challenge.where.not(airtable_id: nil).each_with_object({}) { |c, m| m[c.id] = c.airtable_id }

    at_zones.each do |at_zone|
      next if at_zone.id.blank? || at_zone.external_id.blank?

      begin
        at_challenge_id = Array(at_zone.challenge).first
        db_challenge = at_challenge_id ? challenge_at_to_db[at_challenge_id] : nil

        db_zone = Zone.find_by(airtable_id: at_zone.id) ||
                  (at_zone.db_id.present? ? Zone.find_by(id: at_zone.db_id) : nil) ||
                  Zone.find_by(external_id: at_zone.external_id)

        if db_zone.nil?
          coords = at_zone.coordinates.presence || "[]"
          db_zone = Zone.create!(
            name: at_zone.name,
            external_id: at_zone.external_id,
            coordinates: coords,
            status: STATUS_FROM_AT[at_zone.status] || "unclaimed",
            challenge: db_challenge,
            airtable_id: at_zone.id,
            last_synced_at: Time.current
          )
          at_zone.db_id = db_zone.id.to_s
          airtable_save!(at_zone)
          counts[:created] += 1
        elsif airtable_wins?(db_zone, at_zone)
          coords = at_zone.coordinates.presence || db_zone.coordinates
          db_zone.update!(
            name: at_zone.name,
            external_id: at_zone.external_id,
            coordinates: coords,
            status: STATUS_FROM_AT[at_zone.status] || db_zone.status,
            challenge: db_challenge || db_zone.challenge,
            airtable_id: at_zone.id,
            last_synced_at: Time.current
          )
          at_zone.db_id = db_zone.id.to_s
          airtable_save!(at_zone)
          counts[:updated] += 1
        else
          at_zone.name = db_zone.name
          at_zone.external_id = db_zone.external_id
          at_zone.coordinates = db_zone.coordinates
          at_zone.status = STATUS_TO_AT[db_zone.status]
          at_zone.db_id = db_zone.id.to_s
          at_challenge_rec_id = challenge_db_to_at[db_zone.challenge_id]
          at_zone.challenge = at_challenge_rec_id ? [ at_challenge_rec_id ] : []
          airtable_save!(at_zone)
          db_zone.update_column(:last_synced_at, Time.current)
          counts[:updated] += 1
        end
      rescue => e
        errors << "Zone AT##{at_zone.id}: #{e.message}"
      end
    end

    Zone.where(airtable_id: nil).each do |db_zone|
      begin
        at_challenge_rec_id = challenge_db_to_at[db_zone.challenge_id]
        at_attrs = {
          name: db_zone.name,
          external_id: db_zone.external_id,
          coordinates: db_zone.coordinates,
          status: STATUS_TO_AT[db_zone.status],
          db_id: db_zone.id.to_s
        }
        at_attrs[:challenge] = [ at_challenge_rec_id ] if at_challenge_rec_id
        at_zone = AirtableZone.new(**at_attrs)
        airtable_save!(at_zone)
        db_zone.update!(airtable_id: at_zone.id, last_synced_at: Time.current)
        counts[:created] += 1
      rescue => e
        errors << "Zone DB##{db_zone.id}: #{e.message}"
      end
    end
  end
end
