class Challenge < ApplicationRecord
  has_paper_trail

  enum :status, { unclaimed: 0, pending: 1, claimed: 2 }, default: :unclaimed

  validates :title, presence: true
  validates :zone, presence: true, numericality: { only_integer: true, greater_than: 0 }
  validates :team, presence: true, if: -> { pending? || claimed? }

  before_save :clear_team_if_unclaimed

  private

  def clear_team_if_unclaimed
    self.team = nil if unclaimed?
  end
end
