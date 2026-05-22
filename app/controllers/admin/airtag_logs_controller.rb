class Admin::AirtagLogsController < Admin::BaseController
  def index
    @logs = AirtagApiLog.order(fetched_at: :desc).limit(500)
    last_log = @logs.first
    @next_refresh_at = last_log&.fetched_at&.+ 5.minutes
    @airtag_ping_count = LocationPing.airtag.count
  end

  def refresh
    FetchAirtagLocationsJob.perform_now
    redirect_to admin_airtag_logs_path, notice: "AirTag locations refreshed."
  end
end
