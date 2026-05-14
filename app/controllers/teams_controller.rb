class TeamsController < ApplicationController
  def show
    @team = Team.includes(:house, users: []).find(params[:id])
    @submissions = Submission.where(team: @team)
                             .includes(:challenge, :zone, :user)
                             .order(created_at: :desc)
    @pings = @team.location_pings.order(:pinged_at)
  end
end
