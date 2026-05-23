class AddNightModeStartedAtToGameSettings < ActiveRecord::Migration[8.1]
  def change
    add_column :game_settings, :night_mode_started_at, :datetime
  end
end
