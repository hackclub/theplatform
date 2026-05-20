class AddSimulationTeamToTeams < ActiveRecord::Migration[8.1]
  def change
    add_column :teams, :simulation_team, :boolean, null: false, default: false
  end
end
