class AddTrackingStartAtToGameSettings < ActiveRecord::Migration[8.1]
  def change
    add_column :game_settings, :tracking_start_at, :datetime
  end
end
