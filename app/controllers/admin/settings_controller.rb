class Admin::SettingsController < Admin::BaseController
  def show; end

  def update
    setting = GameSetting.instance
    if setting.update(game_setting_params)
      redirect_to admin_settings_path, notice: "Settings updated."
    else
      redirect_to admin_settings_path, alert: setting.errors.full_messages.to_sentence
    end
  end

  def export
    challenges = Challenge.includes(:zones).order(:title).map do |c|
      {
        title:             c.title,
        description:       c.description.body&.to_html.to_s,
        value:             c.value,
        general:           c.general,
        must_keep_item:    c.must_keep_item,
        individual_media:  c.individual_media,
        graded_at_closing: c.graded_at_closing,
        zone_ids:          c.zones.map { |z| z.external_id || z.id.to_s }
      }
    end

    zones = Zone.all.order(:name).map do |z|
      {
        id:          z.external_id || z.id.to_s,
        name:        z.name,
        coordinates: (JSON.parse(z.coordinates) rescue [])
      }
    end

    payload = {
      exported_at: Time.current.iso8601,
      challenges:  challenges,
      zones:       zones
    }

    send_data JSON.pretty_generate(payload),
              filename: "hctg-settings-#{Date.today}.json",
              type: "application/json",
              disposition: "attachment"
  end

  def import
    json_source = if params[:file].present?
      params[:file].read
    elsif params[:raw_json].present?
      params[:raw_json]
    end

    return redirect_to admin_settings_path, alert: "No JSON provided." unless json_source

    data = JSON.parse(json_source)
    result = perform_import(data)

    msg = "Challenges: #{result[:challenges][:created]} created, " \
          "#{result[:challenges][:updated]} updated, " \
          "#{result[:challenges][:skipped]} skipped. " \
          "Zones: #{result[:zones][:created]} created, " \
          "#{result[:zones][:updated]} updated, " \
          "#{result[:zones][:skipped]} skipped."
    msg += " #{result[:errors].count} error(s): #{result[:errors].first(3).join('; ')}" if result[:errors].any?

    redirect_to admin_settings_path, notice: msg
  rescue JSON::ParserError => e
    redirect_to admin_settings_path, alert: "Invalid JSON: #{e.message}"
  end

  private

  def game_setting_params
    params.require(:game_setting).permit(:game_started, :check_in_interval_hours, :tracking_start_at, :tracking_end_at, :night_mode, :closed_score, :read_only, :points_frozen, :default_map_lat, :default_map_lng, :default_map_zoom, :event_start_date, :event_end_date, :slack_alerts_channel_id)
  end

  def perform_import(data)
    ch_result   = { created: 0, updated: 0, skipped: 0 }
    zone_result = { created: 0, updated: 0, skipped: 0 }
    errors      = []
    challenge_map = {}
    zone_map      = {}

    (data["challenges"] || []).each do |c_data|
      title = c_data["title"].to_s.strip
      next if title.blank?

      challenge = Challenge.find_or_initialize_by(title: title)
      is_new    = challenge.new_record?

      unchanged = !is_new &&
        challenge.value             == (c_data["value"] || 100).to_i &&
        challenge.general           == !!c_data["general"] &&
        challenge.must_keep_item    == !!c_data["must_keep_item"] &&
        challenge.individual_media  == !!c_data["individual_media"] &&
        challenge.graded_at_closing == !!c_data["graded_at_closing"]

      if unchanged && c_data["description"].blank?
        ch_result[:skipped] += 1
        challenge_map[title] = challenge
        next
      end

      challenge.value             = c_data["value"] || 100
      challenge.general           = !!c_data["general"]
      challenge.must_keep_item    = !!c_data["must_keep_item"]
      challenge.individual_media  = !!c_data["individual_media"]
      challenge.graded_at_closing = !!c_data["graded_at_closing"]
      challenge.description      = c_data["description"] if c_data["description"].present?

      if challenge.save
        challenge_map[title] = challenge
        is_new ? ch_result[:created] += 1 : ch_result[:updated] += 1
      else
        errors << "Challenge \"#{title}\": #{challenge.errors.full_messages.join(', ')}"
      end
    rescue => e
      errors << "Challenge \"#{c_data['title']}\": #{e.message}"
    end

    (data["zones"] || []).each do |z_data|
      external_id    = z_data["id"].to_s
      coords         = z_data["coordinates"]
      name           = z_data["name"].to_s

      next if external_id.blank? || coords.blank?

      incoming_coords = coords.to_json
      zone    = Zone.find_or_initialize_by(external_id: external_id)
      is_new  = zone.new_record?

      if zone.persisted? && zone.coordinates == incoming_coords && zone.name == name
        zone_result[:skipped] += 1
        zone_map[external_id] = zone
        next
      end

      zone.name        = name
      zone.coordinates = incoming_coords

      if zone.save
        zone_map[external_id] = zone
        is_new ? zone_result[:created] += 1 : zone_result[:updated] += 1
      else
        errors << "Zone #{external_id}: #{zone.errors.full_messages.join(', ')}"
      end
    rescue => e
      errors << "Zone #{z_data['id']}: #{e.message}"
    end

    (data["challenges"] || []).each do |c_data|
      title     = c_data["title"].to_s.strip
      challenge = challenge_map[title]
      next unless challenge && c_data.key?("zone_ids")

      ids_to_assign = Array(c_data["zone_ids"]).filter_map { |eid| zone_map[eid.to_s]&.id }
      Zone.where(id: ids_to_assign).update_all(challenge_id: challenge.id)
      Zone.where(challenge_id: challenge.id).where.not(id: ids_to_assign).update_all(challenge_id: nil)
    rescue => e
      errors << "Linking zones for \"#{title}\": #{e.message}"
    end

    { challenges: ch_result, zones: zone_result, errors: errors }
  end
end
