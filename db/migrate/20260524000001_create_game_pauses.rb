class CreateGamePauses < ActiveRecord::Migration[8.1]
  def up
    create_table :game_pauses do |t|
      t.datetime :started_at, null: false
      t.datetime :ended_at
      t.string :note
      t.timestamps
    end

    # Infer active pauses from current game state
    setting = GameSetting.first
    return unless setting

    if setting.points_frozen? && setting.points_frozen_at.present?
      GamePause.create!(started_at: setting.points_frozen_at, note: "Points frozen")
    end

    if setting.night_mode? && setting.night_mode_started_at.present?
      GamePause.create!(started_at: setting.night_mode_started_at, note: "Night mode")
    end
  end

  def down
    drop_table :game_pauses
  end
end
