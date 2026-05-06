class StaticPagesController < ApplicationController
  skip_before_action :require_authentication!, only: [ :login ]

  def challenges
    @general_challenges = Challenge.general.order(:title)
    if current_user&.team && @general_challenges.any?
      subs = Submission.where(challenge_id: @general_challenges.map(&:id), team_id: current_user.team_id)
                       .order(created_at: :desc)
      @team_general_subs = subs.group_by(&:challenge_id)
    end
    check_zone_alert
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

    check_zone_alert

    @zones = Zone.includes(:challenge, user: :team).map do |zone|
      coords = JSON.parse(zone.coordinates || "[]") rescue []
      challenge = zone.challenge
      {
        "id"          => zone.external_id || zone.id.to_s,
        "name"        => zone.name,
        "coordinates" => coords,
        "challenge"   => challenge ? {
          "title"       => challenge.title,
          "description" => challenge.description.to_s,
          "points"      => challenge.points,
          "status"      => zone.status,
          "team"        => zone.user&.team&.name
        } : nil
      }
    end
  end

  private

  def check_zone_alert
    return unless current_user&.team&.airtag_slug.present?
    ping = current_user.team.location_pings.order(:pinged_at).last
    return unless ping

    @zone_alert = Zone.includes(:challenge).find do |zone|
      coords = JSON.parse(zone.coordinates || "[]") rescue []
      coords.any? && point_in_polygon?(ping.latitude.to_f, ping.longitude.to_f, coords)
    end
    return unless @zone_alert

    if @zone_alert.claimed?
      @zone_first_submission = @zone_alert.submissions.approved.order(created_at: :asc).includes(user: :team).first
    elsif @zone_alert.pending?
      @zone_first_submission  = @zone_alert.submissions.pending.order(created_at: :asc).includes(user: :team).first
      @zone_team_pending_sub  = @zone_alert.submissions.pending.find_by(team_id: current_user.team_id)
      @zone_team_rejected_sub = @zone_alert.submissions.rejected.where(team_id: current_user.team_id).order(created_at: :desc).first
    end
  end
end
