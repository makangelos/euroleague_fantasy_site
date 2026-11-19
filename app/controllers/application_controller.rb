class ApplicationController < ActionController::Base
  include Authentication
  # Only allow modern browsers supporting webp images, web push, badges, import maps, CSS nesting, and CSS :has.
  allow_browser versions: :modern

  # Changes to the importmap will invalidate the etag for HTML responses
  stale_when_importmap_changes

  helper_method :admin?

  private

  def admin?
    authenticated? && Current.user&.admin?
  end

  # before_action for admin-only actions: anyone else gets 401 Unauthorized (no redirect).
  def require_admin
    return if admin?

    respond_to do |format|
      format.html { render "errors/unauthorized", status: :unauthorized }
      format.any { head :unauthorized }
    end
  end
end
