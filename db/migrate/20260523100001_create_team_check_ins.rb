class CreateTeamCheckIns < ActiveRecord::Migration[8.1]
  def change
    create_table :team_check_ins do |t|
      t.references :team, null: false, foreign_key: true
      t.references :user, null: false, foreign_key: true
      t.timestamps
    end

    add_index :team_check_ins, [ :team_id, :created_at ]
  end
end
