class SyncJob < ApplicationJob
  queue_as :default
  limits_concurrency to: 1, key: "sync"

  def perform
    Sync::All.new.call
  end
end
