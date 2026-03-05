class Admin::SyncController < Admin::BaseController
  def create
    AirtableSyncJob.perform_later(triggered_by: "manual")
    redirect_to admin_root_path, notice: "Sync enqueued."
  end

  def show
    render json: Rails.cache.read(AirtableSyncService::SYNC_STATUS_KEY) || { state: :unknown }
  end
end
