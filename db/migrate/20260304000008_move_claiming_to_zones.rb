class MoveClaimingToZones < ActiveRecord::Migration[8.1]
  def change
    add_column :zones, :status, :integer, default: 0, null: false
    add_column :zones, :user_id, :integer
    add_index :zones, :user_id
    add_foreign_key :zones, :users, on_delete: :nullify

    # Allow multiple zones per challenge
    remove_index :zones, name: "index_zones_on_challenge_id"
    add_index :zones, :challenge_id
  end
end
