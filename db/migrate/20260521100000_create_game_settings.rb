class CreateGameSettings < ActiveRecord::Migration[8.1]
  def change
    create_table :game_settings do |t|
      t.boolean :challenges_revealed, default: false, null: false
      t.timestamps
    end
  end
end
