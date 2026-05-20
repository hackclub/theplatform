module Simulation
  # Runs the FSM loop for a single simulated client.
  # Designed to run in its own Ruby thread.
  class StateMachine
    ZONE_POLL_INTERVAL    = 30  # sim-seconds between polling submission status
    PATIENCE_BASE_MINUTES = 15  # max sim-minutes to wait × patience trait

    def initialize(client, stop_flag, team_reservations)
      @client           = client
      @stop_flag        = stop_flag       # Concurrent::AtomicBoolean
      @reservations     = team_reservations  # Mutex-protected Hash[zone_id => client_id]
      @pending_sub_id   = nil
      @rejection_count  = 0
    end

    def run
      @client.login! or return

      until @stop_flag.true?
        @client.reload_client
        break if @stop_flag.true?

        run = @client.run
        case run.status
        when "paused"
          sleep 0.5
          next
        when "stopped", "completed"
          break
        end

        if @client.sim_client.overridden?
          handle_override
          next
        end

        transition_from(@client.sim_client.state)
      end
    rescue => e
      @client.log_event("error", "Thread crash: #{e.class}: #{e.message}")
      @client.update_state("idle")
    end

    private

    def transition_from(state)
      case state
      when "at_base"        then do_at_base
      when "traveling"      then do_traveling
      when "at_zone"        then do_at_zone
      when "photographing"  then do_photographing
      when "waiting_review" then do_waiting_review
      when "celebrating"    then do_celebrating
      when "reacting"       then do_reacting
      when "rage_quit"      then do_rage_quit
      when "idle"           then do_idle
      else
        @client.update_state("at_base")
      end
    end

    # --- State handlers -------------------------------------------------------

    def do_at_base
      target = select_target
      unless target
        @client.update_state("idle")
        @client.sleep_scaled(60 + rand(60))
        return
      end

      if target.is_a?(Challenge)
        # General challenges don't need travel — submit from wherever we are
        @client.sleep_scaled(15 + rand(30))
        success = @client.submit_challenge(target)
        if success
          sub = Submission.pending.where(challenge_id: target.id, team_id: @client.sim_client.team_id).order(:created_at).last
          @pending_sub_id = sub&.id
          @client.update_state("waiting_review", target_zone: nil)
        end
      else
        reserve(target)
        @client.update_state("traveling", target_zone: target)
        @client.sleep_scaled(5 + rand(10))
      end
    end

    def do_traveling
      zone = @client.sim_client.target_zone
      unless zone
        @client.update_state("at_base")
        return
      end

      from_lat = @client.sim_client.current_latitude || zone_centroid_lat(zone)
      from_lng = @client.sim_client.current_longitude || zone_centroid_lng(zone)

      waypoints = LocationHelper.waypoints_to_zone(from_lat, from_lng, zone)
      waypoints.each do |wp|
        return if @stop_flag.true?
        @client.ping_location(wp[:lat], wp[:lng])
        @client.sleep_scaled(10 + rand(20))
      end

      @client.update_state("at_zone", target_zone: zone)
    end

    def do_at_zone
      zone = @client.sim_client.target_zone
      unless zone
        @client.update_state("at_base")
        return
      end

      zone.reload
      team = @client.sim_client.team

      # If we own the zone and aren't trying to rack up more claims, back off
      if zone.claims.any? { |c| c.team_id == team.id } && @client.sim_client.aggression < 0.6
        release_reservation(zone)
        @client.update_state("at_base", target_zone: nil)
        return
      end

      # Check for duplicate pending by our team
      if Submission.pending.where(zone_id: zone.id, team_id: team.id).exists?
        @client.update_state("at_base")
        release_reservation(zone)
        return
      end

      @client.update_state("photographing", target_zone: zone)
    end

    def do_photographing
      zone = @client.sim_client.target_zone
      unless zone
        @client.update_state("at_base")
        return
      end

      # Simulate the time it takes to frame and snap the photo
      photo_delay = (30 + rand(150)) * (1.2 - @client.sim_client.activity_level)
      @client.sleep_scaled(photo_delay)

      return if @stop_flag.true?

      success = @client.submit_zone(zone)
      if success
        sub = Submission.pending.where(zone_id: zone.id, team_id: @client.sim_client.team_id).order(:created_at).last
        @pending_sub_id = sub&.id
        @client.update_state("waiting_review", target_zone: zone)
      else
        @rejection_count += 1
        @client.update_state("at_base", target_zone: nil)
        release_reservation(zone)
      end
    end

    def do_waiting_review
      return @client.update_state("at_base") unless @pending_sub_id

      max_wait = (@client.sim_client.patience * PATIENCE_BASE_MINUTES * 60).to_i
      waited   = 0

      loop do
        break if @stop_flag.true?

        sub = Submission.find_by(id: @pending_sub_id)
        unless sub
          @client.update_state("at_base")
          @pending_sub_id = nil
          release_reservation(@client.sim_client.target_zone)
          return
        end

        case sub.status
        when "approved"
          @client.log_event("approval", "#{@client.sim_client.display_name}'s submission approved!")
          @pending_sub_id = nil
          @rejection_count = 0
          release_reservation(@client.sim_client.target_zone)
          @client.update_state("celebrating")
          return
        when "rejected"
          @client.log_event("rejection", "#{@client.sim_client.display_name}'s submission rejected: #{sub.rejection_reason}")
          @pending_sub_id = nil
          @rejection_count += 1
          release_reservation(@client.sim_client.target_zone)
          @client.update_state("reacting")
          return
        end

        @client.sleep_scaled(ZONE_POLL_INTERVAL)
        waited += ZONE_POLL_INTERVAL

        if waited >= max_wait
          @client.log_event("info", "#{@client.sim_client.display_name} gave up waiting, moving on")
          @pending_sub_id = nil
          release_reservation(@client.sim_client.target_zone)
          @client.update_state("at_base", target_zone: nil)
          return
        end
      end
    end

    def do_celebrating
      @client.sleep_scaled(30 + rand(60))
      @client.update_state("at_base", target_zone: nil)
    end

    def do_reacting
      if @rejection_count >= 2
        @client.update_state("at_base", target_zone: nil)
        @client.sleep_scaled(60)
      else
        # Try the same zone again
        @client.update_state("at_zone")
        @client.sleep_scaled(15)
      end
    end

    def do_rage_quit
      zone = @client.sim_client.target_zone
      if zone && @client.sim_client.fight_back > rand
        @client.log_event("info", "#{@client.sim_client.display_name} is fighting back to reclaim #{zone&.name}")
        @client.update_state("traveling", target_zone: zone)
      else
        @client.update_state("at_base", target_zone: nil)
        @client.sleep_scaled(30 + rand(60))
      end
    end

    def do_idle
      idle_time = (120 + rand(180)) * (1.5 - @client.sim_client.activity_level)
      @client.sleep_scaled(idle_time)
      @client.update_state("at_base")
    end

    def handle_override
      @client.log_event("info", "#{@client.sim_client.display_name} overridden: #{@client.sim_client.override_instruction}")
      sleep 2
    end

    # --- Target selection ----------------------------------------------------

    def select_target
      c = @client.sim_client
      current_lat = c.current_latitude
      current_lng = c.current_longitude
      max_km      = c.travel_range_km

      zones = Zone.includes(:challenge, :claims).where.not(id: challenged_or_pending_by_team)

      # Filter by travel range if we know where we are
      if current_lat && current_lng && max_km
        zones = zones.select do |z|
          center = LocationHelper.centroid(z)
          next true unless center
          LocationHelper.distance_km(current_lat, current_lng, center[:lat], center[:lng]) <= max_km
        end
      end

      # Filter out zones already reserved by teammates
      reserved = @reservations.keys.map(&:to_i)
      zones = zones.reject { |z| reserved.include?(z.id) && @reservations[z.id] != c.id }

      # Prioritise by personality
      if c.challenge_preference > 0.7
        challenge = available_challenges
        return challenge if challenge
      end

      if c.aggression > 0.6
        stolen = zones.select { |z| z.claimed? && z.claims.none? { |cl| cl.team_id == c.team_id } }
        return stolen.sample if stolen.any?
      end

      unclaimed = zones.select(&:unclaimed?)
      return unclaimed.sample if unclaimed.any?

      # Fall back to any zone we don't already own
      others = zones.reject { |z| z.claims.any? { |cl| cl.team_id == c.team_id } }
      others.sample
    end

    def available_challenges
      team_id = @client.sim_client.team_id
      completed_ids = Submission.approved.where(team_id:).pluck(:challenge_id).compact
      Challenge.general.where.not(id: completed_ids).sample
    end

    def challenged_or_pending_by_team
      team_id = @client.sim_client.team_id
      Submission.pending.where(team_id:).pluck(:zone_id).compact
    end

    # --- Reservation helpers -------------------------------------------------

    def reserve(target)
      return unless target.is_a?(Zone)
      @reservations.store(target.id, @client.sim_client.id)
    end

    def release_reservation(zone)
      return unless zone.is_a?(Zone)
      @reservations.delete(zone.id) if @reservations[zone.id] == @client.sim_client.id
    end

    def zone_centroid_lat(zone)
      LocationHelper.centroid(zone)&.dig(:lat) || 0.0
    end

    def zone_centroid_lng(zone)
      LocationHelper.centroid(zone)&.dig(:lng) || 0.0
    end
  end
end
