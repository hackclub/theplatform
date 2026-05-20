module Simulation
  module LocationHelper
    # Returns the centroid of a zone's polygon.
    def self.centroid(zone)
      coords = JSON.parse(zone.coordinates || "[]") rescue []
      return nil if coords.empty?

      lat = coords.sum { |c| c["lat"].to_f } / coords.size
      lng = coords.sum { |c| c["lng"].to_f } / coords.size
      { lat:, lng: }
    end

    # Returns a random point inside a zone polygon using rejection sampling.
    # Falls back to centroid if sampling fails after 20 attempts.
    def self.random_point_in_zone(zone)
      coords = JSON.parse(zone.coordinates || "[]") rescue []
      return nil if coords.empty?

      lats = coords.map { |c| c["lat"].to_f }
      lngs = coords.map { |c| c["lng"].to_f }
      min_lat, max_lat = lats.minmax
      min_lng, max_lng = lngs.minmax

      20.times do
        lat = min_lat + rand * (max_lat - min_lat)
        lng = min_lng + rand * (max_lng - min_lng)
        return { lat:, lng: } if Zone.point_in_polygon?(lat, lng, coords)
      end

      centroid(zone)
    end

    # Returns intermediate waypoints from (from_lat, from_lng) to a point inside zone.
    # Simulates walking: 3–6 steps with slight noise.
    def self.waypoints_to_zone(from_lat, from_lng, zone, count: nil)
      count ||= 3 + rand(4)
      dest = random_point_in_zone(zone)
      return [] unless dest

      (1..count).map do |i|
        frac = i.to_f / count
        noise_lat = (rand - 0.5) * 0.0002
        noise_lng = (rand - 0.5) * 0.0002
        {
          lat: from_lat + (dest[:lat] - from_lat) * frac + noise_lat,
          lng: from_lng + (dest[:lng] - from_lng) * frac + noise_lng
        }
      end.tap { |wps| wps.last.merge!(dest) }
    end

    # Haversine distance in km between two lat/lng points.
    def self.distance_km(lat1, lng1, lat2, lng2)
      r = 6371.0
      dlat = (lat2 - lat1) * Math::PI / 180
      dlng = (lng2 - lng1) * Math::PI / 180
      a = Math.sin(dlat / 2)**2 +
          Math.cos(lat1 * Math::PI / 180) * Math.cos(lat2 * Math::PI / 180) * Math.sin(dlng / 2)**2
      2 * r * Math.asin(Math.sqrt(a))
    end
  end
end
