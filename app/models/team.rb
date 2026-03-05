class Team < ApplicationRecord
  belongs_to :house
  has_many :users, dependent: :nullify

  validates :number, presence: true, uniqueness: { scope: :house_id }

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
    Zone.pending.where(user: users).includes(:challenge)
  end
end
