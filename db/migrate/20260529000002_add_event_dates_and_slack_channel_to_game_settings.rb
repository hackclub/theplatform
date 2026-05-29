class AddEventDatesAndSlackChannelToGameSettings < ActiveRecord::Migration[8.1]
  def change
    add_column :game_settings, :event_start_date, :date, null: false, default: "2026-05-22"
    add_column :game_settings, :event_end_date, :date, null: false, default: "2026-05-24"
    add_column :game_settings, :slack_alerts_channel_id, :string
  end
end
