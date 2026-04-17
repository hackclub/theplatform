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
