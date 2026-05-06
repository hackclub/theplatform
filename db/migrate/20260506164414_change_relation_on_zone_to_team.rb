class ChangeRelationOnZoneToTeam < ActiveRecord::Migration[8.1]
  def change
    remove_column :zones, :user_id, :integer

    add_reference :zones, :team, null: true, foreign_key: true
  end
end
