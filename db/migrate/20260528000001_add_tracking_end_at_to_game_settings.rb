class AddTrackingEndAtToGameSettings < ActiveRecord::Migration[8.1]
  def change
    add_column :game_settings, :tracking_end_at, :datetime
  end
end
