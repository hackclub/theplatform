class Challenge < ApplicationRecord
  has_paper_trail

  has_many :zones, dependent: :nullify

  validates :title, presence: true
  validates :points, numericality: { only_integer: true, greater_than: 0 }
end
