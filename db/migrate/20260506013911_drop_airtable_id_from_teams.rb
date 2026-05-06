class DropAirtableIdFromTeams < ActiveRecord::Migration[8.1]
  def change
    remove_column :teams, :airtable_id, :string
  end
end
