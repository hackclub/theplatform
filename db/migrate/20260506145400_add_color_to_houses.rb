class AddColorToHouses < ActiveRecord::Migration[8.1]
  def change
    add_column :houses, :color, :string
  end
end
