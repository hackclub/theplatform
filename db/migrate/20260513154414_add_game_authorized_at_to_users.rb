class AddGameAuthorizedAtToUsers < ActiveRecord::Migration[8.1]
  def change
    add_column :users, :game_authorized_at, :datetime
  end
end
