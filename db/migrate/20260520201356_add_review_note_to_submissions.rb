class AddReviewNoteToSubmissions < ActiveRecord::Migration[8.1]
  def change
    add_column :submissions, :review_note, :text
  end
end
