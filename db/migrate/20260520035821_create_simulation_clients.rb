class CreateSimulationClients < ActiveRecord::Migration[8.1]
  def change
    create_table :simulation_clients do |t|
      t.belongs_to :simulation_run, null: false
      t.belongs_to :user,           null: false
      t.belongs_to :team,           null: false
      t.references :target_zone, foreign_key: { to_table: :zones }

      t.string   :state,                null: false, default: "at_base"
      t.float    :current_latitude
      t.float    :current_longitude
      t.datetime :last_action_at
      t.integer  :actions_taken,        null: false, default: 0
      t.boolean  :overridden,           null: false, default: false
      t.text     :override_instruction

      # Personality traits — randomised at seed time
      t.float :aggression,           null: false, default: 0.3
      t.float :patience,             null: false, default: 0.5
      t.float :travel_range_km,      null: false, default: 1.0
      t.float :challenge_preference, null: false, default: 0.2
      t.float :activity_level,       null: false, default: 0.6
      t.float :fight_back,           null: false, default: 0.4

      t.timestamps
    end
  end
end
