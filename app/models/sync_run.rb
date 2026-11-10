class SyncRun < ApplicationRecord
  scope :recent, -> { order(started_at: :desc) }

  def self.track(kind)
    run = create!(kind: kind, started_at: Time.current)
    result = yield
    run.update!(status: "succeeded", finished_at: Time.current, message: result.to_s)
    result
  rescue => e
    run&.update!(status: "failed", finished_at: Time.current, message: "#{e.class}: #{e.message}")
    raise
  end

  def self.last_success
    where(status: "succeeded").recent.first
  end
end
