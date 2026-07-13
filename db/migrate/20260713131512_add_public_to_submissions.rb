class AddPublicToSubmissions < ActiveRecord::Migration[8.1]
  def change
    add_column :submissions, :public, :boolean, default: false, null: false
  end
end
