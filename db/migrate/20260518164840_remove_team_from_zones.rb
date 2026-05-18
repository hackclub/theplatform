class RemoveTeamFromZones < ActiveRecord::Migration[8.1]
  def change
    remove_reference :zones, :team, null: true, foreign_key: true
  end
end
