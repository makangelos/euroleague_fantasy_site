module Sync
  # Full refresh: schedule -> game stats -> fantasy players.
  class All
    def call
      SyncRun.track("schedule") { Sync::Schedule.new.call }
      SyncRun.track("game_stats") { Sync::GameStats.new.call }
      return unless Fantasy::Client.configured?

      begin
        SyncRun.track("fantasy") { Sync::FantasyPlayers.new.call }
      rescue Fantasy::Client::TokenRejected, HttpJson::Error => e
        Rails.logger.warn("[sync] fantasy sync failed: #{e.message}")
      end
    end
  end
end
