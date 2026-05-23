class AddLiveEventFieldsToChallenges < ActiveRecord::Migration[8.1]
  def change
    add_column :challenges, :live_event, :boolean, default: false, null: false
    add_column :challenges, :starts_at, :datetime
    add_column :challenges, :ends_at, :datetime
  end
end
