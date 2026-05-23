class AddBypassLocationModalToUsers < ActiveRecord::Migration[8.1]
  def change
    add_column :users, :bypass_location_modal, :boolean, default: false, null: false
  end
end
