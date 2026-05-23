class AddForceGeolocationToTeams < ActiveRecord::Migration[8.1]
  def change
    add_column :teams, :force_geolocation, :boolean, default: false, null: false
  end
end
