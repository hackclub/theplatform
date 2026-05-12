class AddSlackProfileFieldsToUsers < ActiveRecord::Migration[8.1]
  def change
    add_column :users, :avatar_url,      :string
    add_column :users, :preferred_name,  :string
    add_column :users, :slack_synced_at, :datetime
  end
end
