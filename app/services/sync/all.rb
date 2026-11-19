module Sync
  # Full refresh: schedule -> game stats -> fantasy players -> BasketNews injury report.
  # Each step runs even if an earlier one failed (a failure is recorded on its SyncRun and logged),
  # so e.g. a fantasy API change can't stop the injury report from updating.
  class All
    def call
      step("schedule") { Sync::Schedule.new.call }
      step("game_stats") { Sync::GameStats.new.call }
      step("fantasy") { Sync::FantasyPlayers.new.call } if Fantasy::Client.configured?
      step("injuries") { Sync::Injuries.new.call }
    end

    private

    def step(kind, &)
      SyncRun.track(kind, &)
    rescue StandardError => e
      Rails.logger.error("[sync] #{kind} failed: #{e.class}: #{e.message}")
      Rails.error.report(e, handled: true, context: { sync_step: kind })
      nil
    end
  end
end
