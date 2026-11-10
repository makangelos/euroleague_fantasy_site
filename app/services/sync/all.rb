module Sync
  # Full refresh: schedule -> game stats -> fantasy players -> BasketNews injury report.
  # Clears the cached player table.
  class All
    def call
      SyncRun.track("schedule") { Sync::Schedule.new.call }
      SyncRun.track("game_stats") { Sync::GameStats.new.call }
      if Fantasy::Client.configured?
        begin
          SyncRun.track("fantasy") { Sync::FantasyPlayers.new.call }
        rescue Fantasy::Client::TokenRejected, HttpJson::Error => e
          Rails.logger.warn("[sync] fantasy sync failed: #{e.message}")
        end
      end
      begin
        SyncRun.track("injuries") { Sync::Injuries.new.call }
      rescue Basketnews::InjuryReport::Error, Net::OpenTimeout, Net::ReadTimeout, SocketError => e
        Rails.logger.warn("[sync] injury report failed: #{e.message}")
      end
      Rails.cache.delete(PlayerTable::CACHE_KEY)
    end
  end
end
