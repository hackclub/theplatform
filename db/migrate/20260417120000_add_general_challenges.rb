class AddGeneralChallenges < ActiveRecord::Migration[8.1]
  def change
    add_column :challenges, :general, :boolean, default: false, null: false

    change_column_null :submissions, :zone_id, true

    add_column :submissions, :challenge_id, :integer
    add_index  :submissions, :challenge_id
    add_foreign_key :submissions, :challenges, on_delete: :nullify

    add_column :submissions, :latitude,  :decimal, precision: 10, scale: 7
    add_column :submissions, :longitude, :decimal, precision: 10, scale: 7
  end
end
