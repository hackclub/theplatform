class DropAirtableIdFromHouses < ActiveRecord::Migration[8.1]
  def change
    remove_column :houses, :airtable_id, :string
  end
end
