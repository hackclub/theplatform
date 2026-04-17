class AddIndividualMediaToChallenges < ActiveRecord::Migration[8.1]
  def change
    add_column :challenges, :individual_media, :boolean, default: false, null: false
  end
end
