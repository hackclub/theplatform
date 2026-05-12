class StaticPagesController < ApplicationController
  skip_before_action :require_authentication!, only: [ :login ]

  def home
    @general_challenges = Challenge.general.order(:title)
    if current_user&.team && @general_challenges.any?
      subs = Submission.where(challenge_id: @general_challenges.map(&:id), team_id: current_user.team_id)
                       .order(created_at: :desc)
      @team_general_subs = subs.group_by(&:challenge_id)
    end
    @teammates = current_user&.team&.users&.where.not(id: current_user.id)&.order(:id)&.to_a || []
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

    @zones = Zone.includes(:challenge, :claimed_team).map do |zone|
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
          "status"      => zone.status
        } : nil,
        "team"        => zone.claimed_team.present? ? {
          "name" => zone.claimed_team.name,
          "house" => {
            "name" => zone.claimed_team.house.name,
            "color" => zone.claimed_team.house.color
          }
        } : nil
      }
    end
  end

  private

  def check_zone_alert
    @zone_alert = current_user.team&.current_zone
    return unless @zone_alert

    if @zone_alert.claimed?
      @zone_first_submission = @zone_alert.submissions.approved.order(created_at: :asc).includes(:team).first
    elsif @zone_alert.pending?
      @zone_first_submission  = @zone_alert.submissions.pending.order(created_at: :asc).includes(:team).first
      @zone_team_pending_sub  = @zone_alert.submissions.pending.find_by(team_id: current_user.team_id)
      @zone_team_rejected_sub = @zone_alert.submissions.rejected.where(team_id: current_user.team_id).order(created_at: :desc).first
    end
  end
end
