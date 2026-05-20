require "faraday"
require "faraday/multipart"
require "json"

module Simulation
  # HTTP client for a single simulated user. Manages its own session cookie
  # and CSRF token — mirrors exactly what a browser does.
  class Client
    MEDIA_FILES = Dir[Rails.root.join("test/fixtures/files/simulation/*.{jpg,jpeg,png,gif}")].freeze

    attr_reader :sim_client

    def initialize(sim_client_record)
      @sim_client = sim_client_record
      @run_id     = sim_client_record.simulation_run_id
      @cookies    = {}
      @csrf_token = nil
      @base_url   = ENV.fetch("SIMULATION_TARGET_URL", "http://localhost:3000")
      @submission_id = nil
    end

    # --- Auth ----------------------------------------------------------------

    def login!
      body = { user_id: sim_client.user_id }.to_json
      resp = raw_post("/simulation/login", body, "Content-Type" => "application/json")
      raise "Login failed (#{resp.status})" unless resp.status == 200

      data = JSON.parse(resp.body)
      @csrf_token = data["csrf_token"]
      log_event("info", "Logged in as #{sim_client.display_name}")
      true
    rescue => e
      log_event("error", "Login error: #{e.message}")
      false
    end

    # --- Location ------------------------------------------------------------

    def ping_location(lat, lng)
      post("/simulation/location_ping", { latitude: lat, longitude: lng })
      update_db_position(lat, lng)
    rescue => e
      log_event("error", "Location ping failed: #{e.message}")
    end

    # --- Submissions ---------------------------------------------------------

    def submit_zone(zone)
      media_path = MEDIA_FILES.sample
      return log_event("error", "No media files found. Run simulation:generate_media") unless media_path

      resp = multipart_post("/submissions", {
        "submission[zone_id]" => zone.id.to_s,
        "submission[media]"   => Faraday::FilePart.new(media_path, "image/jpeg")
      })

      if resp.status.in?(200..302)
        log_event("submission", "#{sim_client.display_name} submitted proof for #{zone.name}")
        true
      else
        log_event("error", "Zone submission failed (#{resp.status})")
        false
      end
    rescue => e
      log_event("error", "Zone submit error: #{e.message}")
      false
    end

    def submit_challenge(challenge)
      media_path = MEDIA_FILES.sample
      return false unless media_path

      resp = multipart_post("/submissions", {
        "submission[challenge_id]" => challenge.id.to_s,
        "submission[media]"        => Faraday::FilePart.new(media_path, "image/jpeg")
      })

      if resp.status.in?(200..302)
        log_event("submission", "#{sim_client.display_name} submitted challenge \"#{challenge.title}\"")
        true
      else
        log_event("error", "Challenge submission failed (#{resp.status})")
        false
      end
    rescue => e
      log_event("error", "Challenge submit error: #{e.message}")
      false
    end

    # Always fetches fresh — used to check pause/stop status in loops.
    def run
      SimulationRun.find(@run_id)
    end

    # --- Time ----------------------------------------------------------------

    def sleep_scaled(real_seconds)
      sleep(real_seconds.to_f / run.speed_multiplier)
    end

    # --- DB helpers ----------------------------------------------------------

    def reload_client
      @sim_client = SimulationClient.find(sim_client.id)
    end

    def update_state(new_state, target_zone: :unchanged)
      attrs = { state: new_state, last_action_at: Time.current }
      unless target_zone == :unchanged
        attrs[:target_zone_id] = target_zone&.id
      end
      sim_client.update!(attrs)
      log_event("state_change", "#{sim_client.display_name} → #{new_state}")
    end

    def increment_actions
      sim_client.increment!(:actions_taken)
    end

    def log_event(type, message)
      run.log_event(type, message, client: sim_client)
    end

    private

    # --- HTTP helpers --------------------------------------------------------

    def conn
      @conn ||= Faraday.new(url: @base_url) do |f|
        f.request :multipart
        f.request :url_encoded
        f.response :follow_redirects, limit: 5
        f.adapter :net_http
      end
    end

    def request_headers(extra = {})
      {
        "Cookie"       => cookie_header,
        "X-CSRF-Token" => @csrf_token
      }.merge(extra).compact
    end

    def post(path, params)
      resp = conn.post(path, params, request_headers)
      update_cookies(resp)
      refresh_csrf(resp)
      resp
    end

    def multipart_post(path, payload)
      resp = conn.post(path, payload, request_headers)
      update_cookies(resp)
      refresh_csrf(resp)
      resp
    end

    def raw_post(path, body, headers = {})
      resp = conn.post(path, body, request_headers(headers))
      update_cookies(resp)
      resp
    end

    def cookie_header
      @cookies.map { |k, v| "#{k}=#{v}" }.join("; ")
    end

    def update_cookies(resp)
      set_cookie = resp.headers["set-cookie"]
      return unless set_cookie

      Array(set_cookie).each do |raw|
        name, value = raw.split(";").first.to_s.split("=", 2)
        @cookies[name.strip] = value.to_s.strip if name
      end
    end

    def refresh_csrf(resp)
      if resp.status == 422
        # Token expired — re-fetch from home page
        page = conn.get("/", {}, request_headers)
        match = page.body.to_s.match(/<meta name="csrf-token" content="([^"]+)"/)
        @csrf_token = match[1] if match
      end
    end

    def update_db_position(lat, lng)
      sim_client.update_columns(current_latitude: lat, current_longitude: lng)
    end
  end
end
