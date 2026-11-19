# Runs every 30 minutes (config/recurring.yml) and starts a sync when the timetable says one is due.
class AutoSyncJob < ApplicationJob
  queue_as :default

  def perform(time = Time.current)
    SyncJob.perform_later if Sync::Timetable.new.due?(time)
  end
end
