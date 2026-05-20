class CreateSimulationRuns < ActiveRecord::Migration[8.1]
  def change
    create_table :simulation_runs do |t|
      t.string  :status,                        null: false, default: "setup"
      t.integer :speed_multiplier,              null: false, default: 1
      t.string  :approval_mode,                 null: false, default: "auto_instant"
      t.float   :approval_rate,                 null: false, default: 0.9
      t.integer :auto_delay_seconds,            null: false, default: 120
      t.datetime :started_at
      t.integer :simulated_time_offset_seconds, null: false, default: 0

      t.timestamps
    end
  end
end
