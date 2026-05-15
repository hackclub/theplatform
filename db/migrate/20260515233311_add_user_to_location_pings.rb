class AddUserToLocationPings < ActiveRecord::Migration[8.1]
  def change
    add_reference :location_pings, :user
  end
end
