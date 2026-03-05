class AddAirtableSyncColumnsToZones < ActiveRecord::Migration[8.1]
  def change
    add_column :zones, :airtable_id, :string
    add_column :zones, :last_synced_at, :datetime
    add_index :zones, :airtable_id, unique: true
  end
end
