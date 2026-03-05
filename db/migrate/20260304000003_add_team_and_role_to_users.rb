class AddTeamAndRoleToUsers < ActiveRecord::Migration[8.1]
  def change
    add_reference :users, :team, null: true, foreign_key: true
    add_column :users, :role, :string, null: false, default: "member"
  end
end
