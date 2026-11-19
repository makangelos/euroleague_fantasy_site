module Api
  # GET: last sync status (public; run details only for the admin). POST: start a sync in the
  # background (admin only).
  class SyncsController < ApplicationController
    allow_unauthenticated_access only: :show

    def show
      status = { last_success_at: SyncRun.last_success&.finished_at,
                 running: SyncRun.where(status: "running").where("started_at > ?", 30.minutes.ago).exists? }
      if authenticated?
        status[:runs] = SyncRun.recent.limit(3).map { |run| run.slice(:kind, :status, :started_at, :finished_at, :message) }
      end
      render json: status
    end

    def create
      SyncJob.perform_later
      head :accepted
    end

    private

    # An API call, so no redirect to the sign-in page.
    def request_authentication
      head :unauthorized
    end
  end
end
