# == Schema Information
#
# Table name: users
#
#  id                 :bigint           not null, primary key
#  avatar_url         :string
#  email              :string
#  game_authorized_at :datetime
#  hca_access_token   :text
#  last_synced_at     :datetime
#  name               :string
#  preferred_name     :string
#  role               :string           default("member"), not null
#  slack_synced_at    :datetime
#  created_at         :datetime         not null
#  updated_at         :datetime         not null
#  airtable_id        :string
#  hca_id             :string
#  slack_id           :string
#  team_id            :bigint
#
# Indexes
#
#  index_users_on_airtable_id  (airtable_id) UNIQUE
#  index_users_on_hca_id       (hca_id) UNIQUE
#  index_users_on_team_id      (team_id)
#
# Foreign Keys
#
#  fk_rails_...  (team_id => teams.id)
#
require "test_helper"

class UserTest < ActiveSupport::TestCase
  # test "the truth" do
  #   assert true
  # end
end
