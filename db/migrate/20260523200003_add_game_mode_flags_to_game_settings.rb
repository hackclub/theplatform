class AddGameModeFlagsToGameSettings < ActiveRecord::Migration[8.1]
  def change
    add_column :game_settings, :night_mode, :boolean, default: false, null: false
    add_column :game_settings, :closed_score, :boolean, default: false, null: false
    add_column :game_settings, :read_only, :boolean, default: false, null: false
  end
end
