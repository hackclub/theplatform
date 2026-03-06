class CreateLocationPings < ActiveRecord::Migration[8.1]
  def change
    create_table :location_pings do |t|
      t.integer :team_id, null: false
      t.decimal :latitude, precision: 10, scale: 7, null: false
      t.decimal :longitude, precision: 10, scale: 7, null: false
      t.datetime :pinged_at, null: false
      t.timestamps
    end

    add_index :location_pings, :team_id
    add_index :location_pings, [ :team_id, :pinged_at ], unique: true
    add_foreign_key :location_pings, :teams
  end
end
