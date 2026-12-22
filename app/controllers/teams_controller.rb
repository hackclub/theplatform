class TeamsController < ApplicationController
  before_action :set_team
  before_action :require_captain!, only: [ :edit, :update ]

  def show
    @submissions = Submission.where(team: @team)
                             .where.not(status: :pending)
                             .includes(:challenge, :user, { zone: :challenge }, claim: [ :submission, { stealing_claim: :submission }, { zone: [ :challenge, :claims ] } ])
                             .order(created_at: :desc)
    @pings = @team.location_pings.order(:pinged_at)
    @point_adjustments = @team.point_adjustments.includes(:admin_user).order(created_at: :desc) if current_user.admin?
  end

  def edit
  end

  def update
    name = params.dig(:team, :name).to_s.strip
    new_name = name.presence

    if new_name && new_name.length > 100
      @team.errors.add(:name, "is too long (maximum 100 characters)")
      render :edit, status: :unprocessable_entity
    elsif @team.update(name: new_name)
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
    unless current_user.admin? || @team.captain == current_user
      redirect_to team_path(@team), alert: "Only the team captain can rename this team."
    end
  end
end
