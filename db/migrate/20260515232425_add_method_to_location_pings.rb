class AddMethodToLocationPings < ActiveRecord::Migration[8.1]
  def change
    add_column :location_pings, :method, :string, null: false, default: "airtag"
  end
end
