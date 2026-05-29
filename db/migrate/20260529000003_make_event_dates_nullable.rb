class MakeEventDatesNullable < ActiveRecord::Migration[8.1]
  def change
    change_column_default :game_settings, :event_start_date, from: "2026-05-22", to: nil
    change_column_default :game_settings, :event_end_date,   from: "2026-05-24", to: nil
    change_column_null :game_settings, :event_start_date, true
    change_column_null :game_settings, :event_end_date,   true
  end
end
