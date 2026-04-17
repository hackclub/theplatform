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
