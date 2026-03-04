class Admin::BaseController < ApplicationController
  before_action :require_admin!
  before_action :set_paper_trail_whodunnit

  private

  def require_admin!
    unless current_user&.admin?
      flash[:alert] = "You are not authorized to access this page."
      redirect_to root_path
    end
  end

  def set_paper_trail_whodunnit
    ::PaperTrail.request.whodunnit = current_user&.name || "Anonymous"
  end
end
