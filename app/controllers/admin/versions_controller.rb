class Admin::VersionsController < Admin::BaseController
  def index
    @pagy_versions, @versions = pagy(:offset, PaperTrail::Version.order(created_at: :desc))
  end
end
