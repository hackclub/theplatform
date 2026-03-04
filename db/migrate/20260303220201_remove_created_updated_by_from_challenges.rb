class RemoveCreatedUpdatedByFromChallenges < ActiveRecord::Migration[8.1]
  def change
    remove_reference :challenges, :created_by, foreign_key: { to_table: :users }
    remove_reference :challenges, :updated_by, foreign_key: { to_table: :users }
  end
end
