class StaticPagesController < ApplicationController
  skip_before_action :require_authentication!, only: [ :login ]

  def home
    @general_challenges = Challenge.general.order(:title)
    if current_user&.team && @general_challenges.any?
      subs = Submission.where(challenge_id: @general_challenges.map(&:id), team_id: current_user.team_id)
                       .order(created_at: :desc)
      @team_general_subs = subs.group_by(&:challenge_id)
    end
    @teammates = current_user&.team&.users&.where&.not(id: current_user.id)&.order(:id)&.to_a || []
    load_leaderboard
    check_zone_alert
  end

  def login
    redirect_to root_path if signed_in?
  end

  def map
    @challenges = Challenge.includes(:zones).order(:title)

    @markers = Team.all.map do |team|
      ping = team.last_location_ping
      next if ping.nil?

      house_color = team.house.color.slice(1..)
      {
        lat: ping.latitude,
        lng: ping.longitude,
        label: "#{team.name} (#{helpers.distance_of_time_in_words(ping.created_at, Time.now)} ago)",
        avatarUrl: team.avatar_url,
        backgroundUrl: "https://placehold.co/500/#{house_color}/#{house_color}"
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

  def load_leaderboard
    points_by_team = Zone.claimed
                         .joins(:challenge)
                         .group(:team_id)
                         .sum("challenges.points")

    teams_by_house = Team.includes(:house).group_by(&:house_id)
    team_points    = Hash.new(0).merge(points_by_team)

    @house_rows = House.order(:name).map do |house|
      teams = teams_by_house[house.id] || []
      total = teams.sum { |t| team_points[t.id] }
      { house: house, total: total, team_count: teams.size }
    end.sort_by { |row| [ -row[:total], row[:house].name ] }

    @current_house = current_user&.house
    if @current_house
      house_teams = teams_by_house[@current_house.id] || []
      @team_rows = house_teams.map { |t| { team: t, points: team_points[t.id] } }
                              .sort_by { |row| [ -row[:points], row[:team].number ] }
    end
  end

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
