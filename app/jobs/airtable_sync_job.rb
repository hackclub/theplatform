class AirtableSyncJob < ApplicationJob
  queue_as :default
  retry_on StandardError, wait: :polynomially_longer, attempts: 3

  def perform(triggered_by: "scheduled")
    result = AirtableSyncService.new.sync_all
    if result == :locked
      Rails.logger.info "[AirtableSyncJob] Skipped — already running"
      return
    end
    Rails.logger.info "[AirtableSyncJob] Done (triggered_by=#{triggered_by}). #{result.counts}. #{result.errors.count} errors."
    result.errors.each { |err| Rails.logger.warn "[AirtableSyncJob] #{err}" }
  end
end
