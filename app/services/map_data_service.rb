# frozen_string_literal: true

class MapDataService
  CACHE_KEY = "map_locations_data"
  CACHE_EXPIRATION = 5.minutes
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
    Rails.cache.fetch(CACHE_KEY, expires_in: CACHE_EXPIRATION) do
      fetch_from_api
    end
  end

  private

  def fetch_from_api
    puts "Fetching map data from #{BASE_URL}"
    response = @conn.get
    puts "Received #{response.body.length} locations"
    response.body
  rescue Faraday::TimeoutError => e
    puts "Timeout fetching map data: #{e.message}"
    []
  rescue Faraday::Error => e
    puts "Failed to fetch map data: #{e.class} - #{e.message}"
    []
  end
end
