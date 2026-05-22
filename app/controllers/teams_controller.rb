class TeamsController < ApplicationController
  before_action :set_team
  before_action :require_captain!, only: [ :edit, :update ]

  def show
    @submissions = Submission.where(team: @team)
                             .where.not(status: :pending)
                             .includes(:challenge, :user, { zone: :challenge })
                             .order(created_at: :desc)
    @pings = @team.location_pings.order(:pinged_at)
  end

  def edit; end

  def update
    if @team.update(team_name_params)
      redirect_to team_path(@team), notice: "Team name updated."
    else
      render :edit, status: :unprocessable_entity
    end
  end

  private

  def set_team
    @team = Team.includes(:house, users: []).find(params[:id])
  end

  def require_captain!
    unless current_user == @team.captain
      redirect_to team_path(@team), alert: "Only the team captain can do that."
    end
  end

  def team_name_params
    params.require(:team).permit(:name)
  end
end
