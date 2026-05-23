class Admin::TeamsController < Admin::BaseController
  before_action :set_team, only: [ :show, :edit, :update, :destroy, :refresh_airtag ]
  before_action :load_form_data, only: [ :new, :edit, :create, :update ]

  def index
    @houses = House.includes(teams: :users).order(:name)
  end

  def show
    @members = @team.users.order(:name)
    @pings = @team.location_pings.order(:pinged_at)

    last_airtag = @team.location_pings.airtag.order(:pinged_at).last
    @airtag_location = last_airtag && {
      lat: last_airtag.latitude.to_f, lng: last_airtag.longitude.to_f,
      time: last_airtag.pinged_at.iso8601
    }

    seen_user_ids = []
    @browser_locations = @team.location_pings.browser
      .where("pinged_at > ?", 15.minutes.ago)
      .order(pinged_at: :desc)
      .includes(:user)
      .filter_map do |ping|
        next if seen_user_ids.include?(ping.user_id)
        seen_user_ids << ping.user_id
        { lat: ping.latitude.to_f, lng: ping.longitude.to_f,
          name: ping.user&.display_name || "Unknown",
          avatarUrl: ping.user&.avatar_url.presence,
          time: ping.pinged_at.iso8601 }
      end

    all_locs = [ *(@airtag_location ? [ @airtag_location ] : []), *@browser_locations ]
    @average_location = if all_locs.any?
      { lat: all_locs.sum { |l| l[:lat] } / all_locs.size,
        lng: all_locs.sum { |l| l[:lng] } / all_locs.size }
    end

    @submissions = Submission.where(team: @team)
                             .includes(:challenge, :user, :reviewed_by_user, { zone: :challenge }, { media_attachment: :blob })
                             .order(created_at: :desc)

    @point_adjustments = @team.point_adjustments.includes(:admin_user).order(created_at: :desc)
  end

  def new
    @team = Team.new
  end

  def create
    @team = Team.new(team_params)
    if @team.save
      assign_users
      redirect_to admin_teams_path, notice: "Team created."
    else
      render :new, status: :unprocessable_entity
    end
  end

  def edit; end

  def update
    if @team.update(team_params)
      assign_users
      redirect_to admin_teams_path, notice: "Team updated."
    else
      render :edit, status: :unprocessable_entity
    end
  end

  def refresh_airtag
    if @team.airtag_slug.blank?
      redirect_to admin_team_path(@team), alert: "This team has no AirTag slug configured."
    else
      MapDataService.new.fetch_device(@team.airtag_slug)
      redirect_to admin_team_path(@team), notice: "AirTag refresh queued for #{@team.airtag_slug}."
    end
  end

  def destroy
    @team.destroy
    redirect_to admin_teams_path, notice: "Team deleted."
  end

  private

  def set_team
    @team = Team.find(params[:id])
  end

  def load_form_data
    @houses = House.order(:name)
    @users = User.includes(:team).order(:name)

    if @team.present?
      @captain_options = @team.users
    else
      @captain_options = @users
    end
  end

  def assign_users
    user_ids = Array(params[:user_ids]).map(&:to_i)

    hca_ids = params[:pending_hca_ids].to_s.split(/[\r\n,]+/).map(&:strip).reject(&:blank?)
    hca_ids.each do |hca_id|
      user = User.find_by(hca_id: hca_id) || User.create!(hca_id: hca_id, game_authorized_at: Time.current)
      user_ids << user.id unless user_ids.include?(user.id)
    end

    emails = params[:pending_emails].to_s.split(/[\r\n,]+/).map(&:strip).reject(&:blank?)
    emails.each do |email|
      user = User.find_by(email: email) || User.create!(email: email, game_authorized_at: Time.current)
      SlackProfileService.enrich_from_email(user) if user.preferred_name.blank?
      user_ids << user.id unless user_ids.include?(user.id)
    end

    slack_ids = params[:pending_slack_ids].to_s.split(/[\r\n,]+/).map(&:strip).reject(&:blank?)
    slack_ids.each do |slack_id|
      user = User.find_by(slack_id: slack_id) || User.create!(slack_id: slack_id, game_authorized_at: Time.current)
      user.sync_slack_profile!(force: user.preferred_name.blank?)
      user_ids << user.id unless user_ids.include?(user.id)
    end

    User.where(id: user_ids).update_all(team_id: @team.id)
    @team.users.where.not(id: user_ids).update_all(team_id: nil)
  end

  def team_params
    params.require(:team).permit(:house_id, :captain_id, :number, :airtag_slug, :avatar, :force_geolocation)
  end
end
