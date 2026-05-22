class RenameChallengesRevealedToGameStarted < ActiveRecord::Migration[8.1]
  def change
    rename_column :game_settings, :challenges_revealed, :game_started
  end
end
