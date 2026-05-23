class Admin::LocationDebugController < Admin::BaseController
  def index
    @total_pings = LocationPing.count
    @browser_pings = LocationPing.browser.count
    @airtag_pings = LocationPing.airtag.count
    @recent_pings = LocationPing.browser.order(pinged_at: :desc).limit(50).includes(:team, :user)
    @users_with_browser_pings = User.joins(:location_pings).merge(LocationPing.browser).distinct.count
    @teams_with_browser_pings = Team.joins(:location_pings).merge(LocationPing.browser).distinct.count

    # Per-user breakdown: last browser ping time + total count
    @user_stats = User.joins(:location_pings)
                      .merge(LocationPing.browser)
                      .select("users.*, COUNT(location_pings.id) AS ping_count, MAX(location_pings.pinged_at) AS last_ping_at")
                      .group("users.id")
                      .order("last_ping_at DESC")
  end
end
