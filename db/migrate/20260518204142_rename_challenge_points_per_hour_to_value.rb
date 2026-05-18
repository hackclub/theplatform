class RenameChallengePointsPerHourToValue < ActiveRecord::Migration[8.1]
  def change
    rename_column :challenges, :points_per_hour, :value
  end
end
