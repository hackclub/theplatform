class DropAirtableIdFromChallenges < ActiveRecord::Migration[8.1]
  def change
    remove_column :challenges, :airtable_id, :string
  end
end
