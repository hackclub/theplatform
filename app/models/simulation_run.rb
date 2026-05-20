class SimulationRun < ApplicationRecord
  has_many :simulation_clients, dependent: :destroy
  has_many :simulation_events, dependent: :destroy

  enum :status, {
    setup:     "setup",
    running:   "running",
    paused:    "paused",
    completed: "completed",
    stopped:   "stopped"
  }

  enum :approval_mode, {
    auto_instant: "auto_instant",
    auto_delayed: "auto_delayed",
    manual:       "manual"
  }, prefix: :approval

  scope :active, -> { where(status: [ :running, :paused ]) }

  def self.current
    active.order(created_at: :desc).first
  end

  def simulated_elapsed_seconds
    return simulated_time_offset_seconds unless running? && started_at
    simulated_time_offset_seconds + ((Time.current - started_at) * speed_multiplier).to_i
  end

  def simulated_elapsed_display
    total = simulated_elapsed_seconds
    hours   = total / 3600
    minutes = (total % 3600) / 60
    format("%dh %02dm", hours, minutes)
  end

  def log_event(type, message, client: nil)
    simulation_events.create!(
      event_type:        type,
      message:           message,
      occurred_at:       Time.current,
      simulation_client: client
    )
  end

  def trim_events(max: 1000)
    count = simulation_events.count
    return if count <= max
    cutoff_id = simulation_events.order(occurred_at: :asc).offset(count - max).limit(1).pick(:id)
    SimulationEvent.where(simulation_run: self).where("id < ?", cutoff_id).delete_all if cutoff_id
  end
end
