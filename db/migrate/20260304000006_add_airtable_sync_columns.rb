class AddAirtableSyncColumns < ActiveRecord::Migration[8.1]
  def change
    [ :users, :houses, :teams, :challenges ].each do |table|
      add_column table, :airtable_id, :string
      add_column table, :last_synced_at, :datetime
      add_index table, :airtable_id, unique: true
    end
  end
end
