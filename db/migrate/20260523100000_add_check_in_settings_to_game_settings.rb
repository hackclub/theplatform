class AddCheckInSettingsToGameSettings < ActiveRecord::Migration[8.1]
  def change
    add_column :game_settings, :check_in_interval_hours, :integer, default: 2, null: false
    add_column :game_settings, :game_started_at, :datetime
  end
end
