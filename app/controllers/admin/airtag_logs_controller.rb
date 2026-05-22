class Admin::AirtagLogsController < Admin::BaseController
  def index
    @logs = AirtagApiLog.order(fetched_at: :desc).limit(500).to_a
    @next_refresh_at = @logs.first&.fetched_at&.+ 5.minutes
    @airtag_ping_count = LocationPing.airtag.count
  end

  def refresh
    FetchAirtagLocationsJob.perform_later
    redirect_to admin_airtag_logs_path, notice: "AirTag refresh queued."
  end
end
