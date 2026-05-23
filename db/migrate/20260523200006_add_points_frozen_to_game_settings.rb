class AddPointsFrozenToGameSettings < ActiveRecord::Migration[8.1]
  def change
    add_column :game_settings, :points_frozen, :boolean, default: false, null: false
    add_column :game_settings, :points_frozen_at, :datetime
  end
end
