class AddHeadOfHouseToHouse < ActiveRecord::Migration[8.1]
  def change
    add_reference :houses, :head_of_house
  end
end
