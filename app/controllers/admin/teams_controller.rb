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
    unless @team.airtag_slug.present?
      return redirect_to admin_team_path(@team), alert: "This team has no AirTag slug configured."
    end

    result = MapDataService.new.fetch_device(@team.airtag_slug)
    if result
      redirect_to admin_team_path(@team), notice: "AirTag refreshed (#{result.length} ping(s) received)."
    else
      redirect_to admin_team_path(@team), alert: "AirTag refresh failed — check AirTag logs for details."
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

    emails = params[:pending_emails].to_s.split(/[\r\n,]+/).map(&:strip).reject(&:blank?)
    emails.each do |email|
      user = User.find_by(email: email) || User.create!(email: email, game_authorized_at: Time.current)
      user_ids << user.id unless user_ids.include?(user.id)
    end

    slack_ids = params[:pending_slack_ids].to_s.split(/[\r\n,]+/).map(&:strip).reject(&:blank?)
    slack_ids.each do |slack_id|
      user = User.find_by(slack_id: slack_id) || User.create!(slack_id: slack_id, game_authorized_at: Time.current)
      user_ids << user.id unless user_ids.include?(user.id)
    end

    User.where(id: user_ids).update_all(team_id: @team.id)
    @team.users.where.not(id: user_ids).update_all(team_id: nil)
  end

  def team_params
    params.require(:team).permit(:house_id, :captain_id, :number, :airtag_slug, :avatar)
  end
end
