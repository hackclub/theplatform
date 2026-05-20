class AddSimulationUserToUsers < ActiveRecord::Migration[8.1]
  def change
    add_column :users, :simulation_user, :boolean, null: false, default: false
  end
end
