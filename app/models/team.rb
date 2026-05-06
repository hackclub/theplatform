# == Schema Information
#
# Table name: teams
#
#  id             :bigint           not null, primary key
#  airtag_slug    :string
#  last_synced_at :datetime
#  number         :integer          not null
#  created_at     :datetime         not null
#  updated_at     :datetime         not null
#  airtable_id    :string
#  house_id       :bigint           not null
#
# Indexes
#
#  index_teams_on_airtable_id          (airtable_id) UNIQUE
#  index_teams_on_house_id             (house_id)
#  index_teams_on_house_id_and_number  (house_id,number) UNIQUE
#
# Foreign Keys
#
#  fk_rails_...  (house_id => houses.id)
#
class Team < ApplicationRecord
  has_paper_trail
  belongs_to :house
  has_many :users, dependent: :nullify
  has_many :location_pings, dependent: :destroy

  validates :number, presence: true, uniqueness: { scope: :house_id }
  validates :airtag_slug, uniqueness: { allow_blank: true }

  def name
    "#{house.name} #{number}"
  end

  def points
    users.sum(&:points)
  end

  def claimed_zones
    Zone.claimed.where(user: users).includes(:challenge)
  end

  def pending_zones
    Zone.pending.joins(:submissions)
               .where(submissions: { team_id: id, status: Submission.statuses[:pending] })
               .distinct.includes(:challenge)
  end
end
