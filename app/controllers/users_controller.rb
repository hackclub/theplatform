class UsersController < ApplicationController
  def show
    @user = User.includes(team: :house).find(params[:id])
    @submissions = Submission.where(user: @user)
                             .includes(:challenge, :zone, :team)
                             .order(created_at: :desc)
    @teammates = @user.team ? @user.team.users.where.not(id: @user.id) : User.none

    if current_user.admin?
      @pings = @user.location_pings
    end
  end
end
