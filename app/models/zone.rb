# == Schema Information
#
# Table name: zones
#
#  id             :bigint           not null, primary key
#  coordinates    :string
#  last_synced_at :datetime
#  name           :string
#  status         :integer          default("unclaimed"), not null
#  created_at     :datetime         not null
#  updated_at     :datetime         not null
#  airtable_id    :string
#  challenge_id   :bigint
#  external_id    :string
#  user_id        :integer
#
# Indexes
#
#  index_zones_on_airtable_id   (airtable_id) UNIQUE
#  index_zones_on_challenge_id  (challenge_id)
#  index_zones_on_external_id   (external_id) UNIQUE
#  index_zones_on_user_id       (user_id)
#
# Foreign Keys
#
#  fk_rails_...  (challenge_id => challenges.id) ON DELETE => nullify
#  fk_rails_...  (user_id => users.id) ON DELETE => nullify
#
class Zone < ApplicationRecord
  has_paper_trail
  belongs_to :challenge, optional: true
  belongs_to :user, optional: true
  has_many :submissions, dependent: :destroy

  attribute :status, :integer, default: 0
  enum :status, { unclaimed: 0, pending: 1, claimed: 2 }

  validates :coordinates, presence: true

  def claiming_team
    user&.team
  end
end
