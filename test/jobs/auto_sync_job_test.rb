require "test_helper"

class AutoSyncJobTest < ActiveJob::TestCase
  test "enqueues a sync only when the timetable says so" do
    zone = Time.find_zone(Sync::Timetable::TIME_ZONE)
    assert_enqueued_with(job: SyncJob) { AutoSyncJob.perform_now(zone.parse("2026-11-24 10:00")) }
    assert_no_enqueued_jobs(only: SyncJob) { AutoSyncJob.perform_now(zone.parse("2026-11-24 13:30")) }
  end
end
