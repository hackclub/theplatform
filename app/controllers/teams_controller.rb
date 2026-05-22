class TeamsController < ApplicationController
  def show
    @team = Team.includes(:house, users: []).find(params[:id])
    @submissions = Submission.where(team: @team)
                             .where.not(status: :pending)
                             .includes(:challenge, :user, { zone: :challenge })
                             .order(created_at: :desc)
    @pings = @team.location_pings.order(:pinged_at)
  end
end
