class AddColorToMapPins < ActiveRecord::Migration[8.1]
  def change
    add_column :map_pins, :color, :string, default: "#ef4444", null: false
  end
end
