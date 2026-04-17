class AddMustKeepItemToChallenges < ActiveRecord::Migration[8.1]
  def change
    add_column :challenges, :must_keep_item, :boolean, default: false, null: false
  end
end
