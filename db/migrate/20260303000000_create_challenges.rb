class CreateChallenges < ActiveRecord::Migration[8.1]
  def change
    create_table :challenges do |t|
      t.string :title, null: false
      t.text :description
      t.integer :zone, null: false
      t.integer :status, null: false, default: 0
      t.string :team

      t.timestamps
    end
  end
end
