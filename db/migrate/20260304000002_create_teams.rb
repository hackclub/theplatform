class CreateTeams < ActiveRecord::Migration[8.1]
  def change
    create_table :teams do |t|
      t.references :house, null: false, foreign_key: true
      t.integer :number, null: false

      t.timestamps
    end

    add_index :teams, [ :house_id, :number ], unique: true
  end
end
