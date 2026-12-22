class HousesController < ApplicationController
  def show
    @house = House.includes(teams: :users).find(params[:id])
    Team.preload_points(@house.teams)
    @teams = @house.teams.includes(:users).order(:number)
    @submissions = Submission.joins(team: :house)
                             .where(teams: { house_id: @house.id })
                             .includes(:challenge, { zone: :challenge }, :user, :team)
                             .order(created_at: :desc)
  end
end
