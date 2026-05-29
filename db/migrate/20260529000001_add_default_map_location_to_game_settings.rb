class AddDefaultMapLocationToGameSettings < ActiveRecord::Migration[8.1]
  def change
    add_column :game_settings, :default_map_lat, :decimal, precision: 10, scale: 7
    add_column :game_settings, :default_map_lng, :decimal, precision: 10, scale: 7
    add_column :game_settings, :default_map_zoom, :integer, default: 13, null: false
  end
end
