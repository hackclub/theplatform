# == Schema Information
#
# Table name: challenges
#
#  id               :bigint           not null, primary key
#  description      :text
#  general          :boolean          default(FALSE), not null
#  individual_media :boolean          default(FALSE), not null
#  last_synced_at   :datetime
#  must_keep_item   :boolean          default(FALSE), not null
#  points           :integer          default(100), not null
#  status           :integer          default(0), not null
#  title            :string           not null
#  created_at       :datetime         not null
#  updated_at       :datetime         not null
#  airtable_id      :string
#  user_id          :bigint
#
# Indexes
#
#  index_challenges_on_airtable_id  (airtable_id) UNIQUE
#  index_challenges_on_user_id      (user_id)
#
# Foreign Keys
#
#  fk_rails_...  (user_id => users.id)
#
class Challenge < ApplicationRecord
  has_paper_trail

  has_rich_text :description

  has_many :zones, dependent: :nullify
  has_many :submissions

  scope :general,    -> { where(general: true) }
  scope :zone_based, -> { where(general: false) }

  validates :title, presence: true
  validates :points, numericality: { only_integer: true, greater_than: 0 }
end
