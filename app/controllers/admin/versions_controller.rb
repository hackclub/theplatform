class Admin::VersionsController < Admin::BaseController
  def index
    @versions = PaperTrail::Version.order(created_at: :desc).limit(200)
  end
end
