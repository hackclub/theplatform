class DropAirtableIdFromZones < ActiveRecord::Migration[8.1]
  def change
    remove_column :zones, :airtable_id, :string
  end
end
