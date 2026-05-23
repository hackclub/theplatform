# == Schema Information
#
# Table name: challenges
# Database name: primary
#
#  id                :bigint           not null, primary key
#  description       :text
#  ends_at           :datetime
#  general           :boolean          default(FALSE), not null
#  graded_at_closing :boolean          default(FALSE), not null
#  individual_media  :boolean          default(FALSE), not null
#  last_synced_at    :datetime
#  live_event        :boolean          default(FALSE), not null
#  must_keep_item    :boolean          default(FALSE), not null
#  starts_at         :datetime
#  status            :integer          default(0), not null
#  title             :string           not null
#  value             :integer          default(100), not null
#  created_at        :datetime         not null
#  updated_at        :datetime         not null
#  user_id           :bigint
#
# Indexes
#
#  index_challenges_on_user_id  (user_id)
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
  scope :live_events, -> { where(live_event: true) }
  scope :running_live_events, -> { live_events.where("starts_at <= ? AND ends_at >= ?", Time.current, Time.current).order(:starts_at) }

  validates :title, presence: true
  validates :value, numericality: { only_integer: true, greater_than: 0 }
end
