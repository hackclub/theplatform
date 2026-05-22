class CreateAirtagApiLogs < ActiveRecord::Migration[8.1]
  def change
    create_table :airtag_api_logs do |t|
      t.datetime :fetched_at, null: false
      t.text :response_body
      t.integer :location_count, default: 0, null: false
      t.boolean :success, default: true, null: false

      t.timestamps
    end

    add_index :airtag_api_logs, :fetched_at
  end
end
