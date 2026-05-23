class AddMockToTeamCheckIns < ActiveRecord::Migration[8.1]
  def change
    add_column :team_check_ins, :mock, :boolean, default: false, null: false
  end
end
