module Api
  # GET: last sync status. POST: start a sync in the background.
  class SyncsController < ApplicationController
    def show
      runs = SyncRun.recent.limit(3).map { |run| run.slice(:kind, :status, :started_at, :finished_at, :message) }
      render json: { last_success_at: SyncRun.last_success&.finished_at, runs: runs,
                     running: SyncRun.where(status: "running").where("started_at > ?", 30.minutes.ago).exists? }
    end

    def create
      SyncJob.perform_later
      head :accepted
    end
  end
end
