# frozen_string_literal: true

class MapDataService
  CACHE_KEY = "map_locations_data"
  CACHE_EXPIRATION = 1.minute
  BASE_URL = ENV.fetch("MAP_API_URL", "https://api.example.com/locations")

  def initialize
    @conn = Faraday.new(url: BASE_URL) do |f|
      f.options[:timeout] = 30
      f.options[:open_timeout] = 30
      f.request :json
      f.response :json, parser_options: { symbolize_names: true }
      f.response :raise_error
      f.headers["Authorization"] = "Bearer #{ENV.fetch('MAP_API_TOKEN')}"
    end
  end

  def fetch_locations
    # Rails.cache.fetch(CACHE_KEY, expires_in: CACHE_EXPIRATION) do
    #   fetch_from_api
    # end

    []
  end

  def force_fetch
    Rails.cache.fetch(CACHE_KEY, expires_in: CACHE_EXPIRATION, force: true) do
      fetch_from_api
    end
  end

  def fetch_device(slug)
    fetched_at = Time.current
    response = @conn.get("/devices/#{slug}")
    location = response.body
    locations = location.is_a?(Array) ? location : [ location ]
    persist_pings(locations)
    AirtagApiLog.create(fetched_at:, response_body: locations.to_json, location_count: locations.length, success: true)
  rescue Faraday::TimeoutError => e
    AirtagApiLog.create(fetched_at: Time.current, response_body: { error: e.class, message: e.message }.to_json, location_count: 0, success: false)
  rescue Faraday::Error => e
    AirtagApiLog.create(fetched_at: Time.current, response_body: { error: e.class, message: e.message }.to_json, location_count: 0, success: false)
  end

  private

  def fetch_from_api
    fetched_at = Time.current
    puts "Fetching map data from #{BASE_URL}"
    response = @conn.get("/devices")
    locations = response.body
    puts "Received #{locations.length} locations"
    persist_pings(locations)
    AirtagApiLog.create(fetched_at:, response_body: locations.to_json, location_count: locations.length, success: true)
    locations
  rescue Faraday::TimeoutError => e
    puts "Timeout fetching map data: #{e.message}"
    AirtagApiLog.create(fetched_at: Time.current, response_body: { error: e.class, message: e.message }.to_json, location_count: 0, success: false)
    []
  rescue Faraday::Error => e
    puts "Failed to fetch map data: #{e.class} - #{e.message}"
    AirtagApiLog.create(fetched_at: Time.current, response_body: { error: e.class, message: e.message }.to_json, location_count: 0, success: false)
    []
  end

  def persist_pings(locations)
    slugs = locations.map { |loc| loc[:label] }.compact
    return if slugs.empty?

    tracking_start_at = GameSetting.instance.tracking_start_at
    teams_by_slug = Team.where(airtag_slug: slugs).index_by(&:airtag_slug)

    locations.each do |loc|
      team = teams_by_slug[loc[:label]]
      next unless team

      pinged_at = Time.zone.parse(loc[:timestamp].to_s) rescue nil
      next unless pinged_at
      next if tracking_start_at && pinged_at < tracking_start_at

      lat = loc[:latitude] || loc[:lat]
      lng = loc[:longitude] || loc[:lng]
      next unless lat && lng

      LocationPing.find_or_create_by(team: team, pinged_at: pinged_at) do |p|
        p.latitude = lat
        p.longitude = lng
      end
    end
  rescue => e
    puts "Error persisting pings: #{e.message}"
  end
end
