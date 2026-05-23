class UsersController < ApplicationController
  def show
    @user = User.includes(team: :house).find(params[:id])
    @submissions = Submission.where(user: @user)
                             .includes(:challenge, :zone, :team)
                             .order(created_at: :desc)
    @teammates = @user.team ? @user.team.users.where.not(id: @user.id) : User.none

    if current_user.admin?
      browser_pings = @user.location_pings.browser.order(pinged_at: :asc)
      airtag_pings  = @user.team ? @user.team.location_pings.airtag.order(pinged_at: :asc) : LocationPing.none
      @pings = (browser_pings.to_a + airtag_pings.to_a).sort_by(&:pinged_at)
      @point_adjustments = @user.team ? @user.team.point_adjustments.includes(:admin_user).order(created_at: :desc) : PointAdjustment.none
    end
  end
end
