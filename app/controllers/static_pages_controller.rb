class StaticPagesController < ApplicationController
  skip_before_action :require_authentication!, only: [ :login, :leaderboard ]

  # Illustrative examples shown on the login page — not real game data.
  # kind: "zone" (tied to a location) or "quest" (general challenge, open to anyone).
  EXAMPLE_CHALLENGES = [
    { kind: "zone",  name: "Washington Square Arch", blurb: "Get your whole team in frame under the arch, doing your house's pose." },
    { kind: "zone",  name: "Bryant Park",            blurb: "Find a book in the reading room with your team's number somewhere on the cover." },
    { kind: "zone",  name: "Grand Central Terminal", blurb: "Whisper your house name across the Whispering Gallery and record the reaction." },
    { kind: "zone",  name: "Brooklyn Bridge",        blurb: "Cross the bridge and take a team photo with the skyline behind you." },
    { kind: "zone",  name: "Times Square",           blurb: "Find a billboard with a color matching your house and pose in front of it." },
    { kind: "zone",  name: "The High Line",          blurb: "Walk the full length and film a 10-second recap of what you saw." },
    { kind: "quest", name: "Speedrun",               blurb: "Be one of the first three teams to claim any zone today." },
    { kind: "quest", name: "Team Spirit",            blurb: "Get a photo with another team wearing your house colors." },
    { kind: "quest", name: "Subway Scholar",         blurb: "Name every subway line you rode today, on camera." },
    { kind: "quest", name: "Street Performer",       blurb: "Film your team performing a 15-second skit for strangers." }
  ].freeze

  def home
    setting = GameSetting.instance
    @game_started = setting.game_started
    @night_mode   = setting.night_mode?
    @read_only    = setting.read_only?
    @closed_score = setting.closed_score?
    mock_id = session[:mock_live_challenge_id] if real_user&.admin?
    @live_event = if mock_id
      Challenge.find_by(id: mock_id)
    elsif @game_started
      Challenge.running_live_events.first
    end
    if @game_started
      @general_challenges = Challenge.general.with_rich_text_description.order(:title)
      @has_quests = @general_challenges.any?
      if current_user&.team && @has_quests
        subs = Submission.where(challenge_id: @general_challenges.map(&:id), team_id: current_user.team_id)
                         .order(created_at: :desc)
        @team_general_subs = subs.group_by(&:challenge_id)
      end
    else
      @has_quests = Challenge.general.exists?
    end
    @teammates = current_user&.team&.users&.where&.not(id: current_user.id)&.order(:id)&.to_a || []
    check_zone_alert
  end

  def leaderboard
    scores_closed = GameSetting.instance.closed_score?
    @admin_scores_closed = scores_closed && current_user&.admin?
    @closed_score = scores_closed && !current_user&.admin?
    load_leaderboard
    @recent_submissions = Submission.where(status: [ :approved, :rejected ])
                                    .includes(:user, :team, :challenge, zone: :challenge)
                                    .order(reviewed_at: :desc)
                                    .limit(30)
  end

  def login
    redirect_to root_path if signed_in?
    @example_challenges = EXAMPLE_CHALLENGES.sample(6)
  end

  def map
    @game_started = GameSetting.instance.game_started
    @challenges = Challenge.includes(:zones).with_rich_text_description.order(:title)

    is_admin = current_user&.admin?

    @map_pins = MapPin.includes(:created_by_user).all.map do |p|
      { id: p.id, title: p.title, description: p.description, lat: p.latitude.to_f, lng: p.longitude.to_f, color: p.color || "#ef4444" }
    end

    my_ping = current_user&.team&.best_location_ping
    @my_location = my_ping ? { lat: my_ping.latitude.to_f, lng: my_ping.longitude.to_f } : nil

    setting = GameSetting.instance
    @default_map_location = if setting.default_map_lat && setting.default_map_lng
      { lat: setting.default_map_lat.to_f, lng: setting.default_map_lng.to_f, zoom: setting.default_map_zoom }
    end

    # Live team location markers are gated behind SHOW_LIVE_LOCATIONS — off by
    # default since the event this instance ran is over. See README for how
    # to re-enable this if you're running your own game.
    @airtag_markers = if ENV["SHOW_LIVE_LOCATIONS"] == "true"
      Team.includes(:users).all.filter_map do |team|
        ping = team.best_location_ping
        next if ping.nil?

        house_color = team.house.color.slice(1..)
        {
          lat: ping.latitude.to_f,
          lng: ping.longitude.to_f,
          teamName: (is_admin || @game_started) ? team.name : "Team #{team.number}",
          timeAgo: helpers.distance_of_time_in_words(ping.pinged_at, Time.now),
          avatarUrl: team.avatar_url,
          backgroundUrl: "https://placehold.co/500/#{house_color}/#{house_color}",
          members: team.users.map { |u|
            {
              name: u.display_name,
              avatarUrl: u.avatar_url.presence || "https://placehold.co/500/#{house_color}/white?text=#{CGI.escape(u.display_initial)}"
            }
          }
        }
      end
    else
      []
    end

    check_zone_alert

    pauses = GamePause.all.to_a
    sorted_zones = Zone.includes({ challenge: :rich_text_description }, claims: [ :submission, { stealing_claim: :submission }, { team: :house } ]).order(:id).to_a
    @zones = sorted_zones.each_with_index.map do |zone, index|
      coords = JSON.parse(zone.coordinates || "[]") rescue []
      last_claim = zone.claims.max_by(&:id)
      challenge = zone.challenge
      position = index + 1
      claim_team_name = last_claim && (is_admin || @game_started) ? last_claim.team.name : last_claim ? "Team #{last_claim.team.number}" : nil
      {
        "id"          => zone.id.to_s,
        "external_id" => zone.external_id,
        "name"        => zone.name,
        "position"    => position,
        "coordinates" => coords,
        "challenge"   => challenge && @game_started ? {
          "title"       => challenge.title,
          "description" => challenge.description.to_s,
          "value"      => challenge.value
        } : nil,
        "status"      => zone.status,
        "current_claim" => last_claim ? {
          "duration_seconds" => last_claim.duration_seconds(pauses:),
          "team" => {
            "name" => claim_team_name,
            "house" => {
              "name" => last_claim.team.house.name,
              "color" => last_claim.team.house.color
            }
          }
        } : nil
      }
    end

    if @zone_alert
      @zone_alert_position = @zones.find { |z| z["id"] == @zone_alert.id.to_s }&.dig("position")
    end

    @teams = Team.includes(:house).order(:number).map do |team|
      {
        "id"     => team.id,
        "name"   => (is_admin || @game_started) ? team.name : "Team #{team.number}",
        "number" => team.number,
        "house"  => { "name" => team.house.name, "color" => team.house.color }
      }
    end
  end

  private

  def load_leaderboard
    return if @closed_score

    houses = House.includes(teams: :users).order(:name).to_a
    Team.preload_points(houses.flat_map(&:teams))

    @house_rows = houses.map do |house|
      team_rows = house.teams.map { |t| { team: t, points: t.points } }
                             .sort_by { |r| [ -r[:points], r[:team].number ] }
      { house: house, total: house.points, team_count: house.teams.size, teams: team_rows }
    end.sort_by { |row| [ -row[:total], row[:house].name ] }

    current_house_id = current_user&.team&.house_id
    @current_house = houses.find { |house| house.id == current_house_id }
    if @current_house
      @team_rows = @current_house.teams.map { |t| { team: t, points: t.points } }
                              .sort_by { |row| [ -row[:points], row[:team].number ] }
    end
  end

  def check_zone_alert
    @zone_alert = current_user.team&.current_zone
    return unless @zone_alert

    if @zone_alert.claimed?
      @zone_claiming_submission = @zone_alert.claims.last.submission
    end

    if @zone_alert.pending? || @zone_alert.challenged?
      @zone_first_submission  = @zone_alert.submissions.pending.order(created_at: :asc).includes(:team).first
      @zone_team_pending_sub  = @zone_alert.submissions.pending.find_by(team_id: current_user.team_id)
    end

    last_submission = @zone_alert.submissions.where(team_id: current_user.team_id).order(created_at: :desc).first
    if last_submission&.rejected?
      @zone_team_rejected_sub = last_submission
    end
  end
end
