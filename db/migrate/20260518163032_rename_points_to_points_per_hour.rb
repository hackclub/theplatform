class RenamePointsToPointsPerHour < ActiveRecord::Migration[8.1]
  def change
    rename_column :challenges, :points, :points_per_hour
  end
end
