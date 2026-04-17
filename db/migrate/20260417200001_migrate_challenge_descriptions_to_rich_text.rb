class MigrateChallengeDescriptionsToRichText < ActiveRecord::Migration[8.1]
  def up
    Challenge.find_each do |challenge|
      raw = challenge.read_attribute(:description)
      next if raw.blank?
      next if ActionText::RichText.exists?(record_type: "Challenge", record_id: challenge.id, name: "description")

      ActionText::RichText.create!(
        record_type: "Challenge",
        record_id: challenge.id,
        name: "description",
        body: "<div>#{ERB::Util.html_escape(raw)}</div>"
      )
    end
  end

  def down
    ActionText::RichText.where(record_type: "Challenge", name: "description").destroy_all
  end
end
