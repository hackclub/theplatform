class CreateSimulationEvents < ActiveRecord::Migration[8.1]
  def change
    create_table :simulation_events do |t|
      t.belongs_to :simulation_run,    null: false
      t.belongs_to :simulation_client

      t.string   :event_type,  null: false
      t.text     :message,     null: false
      t.datetime :occurred_at, null: false

      t.timestamps
    end

    add_index :simulation_events, :occurred_at
  end
end
