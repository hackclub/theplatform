class UpdateChallengesSchema < ActiveRecord::Migration[8.1]
  def change
    add_reference :challenges, :user, null: true, foreign_key: true
    add_column :challenges, :points, :integer, null: false, default: 100

    remove_column :challenges, :team, :string
    remove_column :challenges, :zone, :integer
    remove_column :challenges, :coordinates, :string
  end
end
