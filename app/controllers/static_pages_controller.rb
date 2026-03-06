class StaticPagesController < ApplicationController
  skip_before_action :require_authentication!, only: [ :login ]

  def home
    check_unclaimed_zone_alert
  end

  def login
    redirect_to root_path if signed_in?
  end

  def map
    @challenges = Challenge.includes(:zones).order(:title)

    locations = MapDataService.new.fetch_locations
    @markers = locations.map do |loc|
      {
        lat: loc[:latitude] || loc[:lat],
        lng: loc[:longitude] || loc[:lng],
        label: [ loc[:label], loc[:timestamp] ].compact.join(" ")
      }
    end

    check_unclaimed_zone_alert

    @zones = Zone.includes(:challenge, user: :team).map do |zone|
      coords = JSON.parse(zone.coordinates || "[]") rescue []
      challenge = zone.challenge
      {
        "id"          => zone.external_id || zone.id.to_s,
        "name"        => zone.name,
        "coordinates" => coords,
        "challenge"   => challenge ? {
          "title"       => challenge.title,
          "description" => challenge.description,
          "points"      => challenge.points,
          "status"      => zone.status,
          "team"        => zone.user&.team&.name
        } : nil
      }
    end
  end

  private

  def check_unclaimed_zone_alert
    return unless current_user&.team&.airtag_slug.present?
    latest_ping = current_user.team.location_pings.order(:pinged_at).last
    return unless latest_ping

    unclaimed = Zone.unclaimed.all
    @unclaimed_zone_alert = unclaimed.find do |zone|
      coords = JSON.parse(zone.coordinates || "[]") rescue []
      coords.any? && point_in_polygon?(latest_ping.latitude.to_f, latest_ping.longitude.to_f, coords)
    end
  end
end
