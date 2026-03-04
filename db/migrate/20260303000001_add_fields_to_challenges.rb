class AddFieldsToChallenges < ActiveRecord::Migration[8.1]
  def change
    add_column :challenges, :coordinates, :string
    add_reference :challenges, :created_by, null: true, foreign_key: { to_table: :users }
    add_reference :challenges, :updated_by, null: true, foreign_key: { to_table: :users }
  end
end
