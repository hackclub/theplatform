# == Schema Information
#
# Table name: team_check_ins
# Database name: primary
#
#  id         :bigint           not null, primary key
#  mock       :boolean          default(FALSE), not null
#  created_at :datetime         not null
#  updated_at :datetime         not null
#  team_id    :bigint           not null
#  user_id    :bigint           not null
#
# Indexes
#
#  index_team_check_ins_on_team_id                 (team_id)
#  index_team_check_ins_on_team_id_and_created_at  (team_id,created_at)
#  index_team_check_ins_on_user_id                 (user_id)
#
# Foreign Keys
#
#  fk_rails_...  (team_id => teams.id)
#  fk_rails_...  (user_id => users.id)
#
class TeamCheckIn < ApplicationRecord
  belongs_to :team
  belongs_to :user

  has_one_attached :image

  validate :image_present
  validate :image_is_an_image, if: -> { image.attached? }

  private

  def image_present
    errors.add(:image, "must be attached") unless image.attached?
  end

  def image_is_an_image
    unless image.blob.content_type.start_with?("image/")
      errors.add(:image, "must be an image file")
    end
  end
end
