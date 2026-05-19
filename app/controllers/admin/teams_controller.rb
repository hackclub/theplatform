class Admin::TeamsController < Admin::BaseController
  before_action :set_team, only: [ :show, :edit, :update, :destroy ]
  before_action :load_form_data, only: [ :new, :edit, :create, :update ]

  def index
    @houses = House.includes(teams: :users).order(:name)
  end

  def show
    @pings = @team.location_pings.order(:pinged_at)
    @submissions = Submission.where(team: @team)
                             .includes(:challenge, :zone, :user)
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
    User.where(id: user_ids).update_all(team_id: @team.id)
    @team.users.where.not(id: user_ids).update_all(team_id: nil)
  end

  def team_params
    params.require(:team).permit(:house_id, :captain_id, :number, :airtag_slug, :avatar)
  end
end
