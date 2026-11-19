# Admin-only history of data syncs, one row per step (schedule, game stats, fantasy, injuries).
class LogsController < ApplicationController
  PER_PAGE = 100

  allow_unauthenticated_access # non-admins get 401 from require_admin instead of a sign-in redirect
  before_action :require_admin

  def index
    @failed_only = params[:status] == "failed"
    @page = [ params[:page].to_i, 1 ].max
    runs = SyncRun.recent
    runs = runs.where(status: "failed") if @failed_only
    @runs = runs.offset((@page - 1) * PER_PAGE).limit(PER_PAGE + 1).to_a
    @more = @runs.size > PER_PAGE
    @runs = @runs.first(PER_PAGE)
  end
end
