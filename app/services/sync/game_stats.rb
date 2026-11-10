module Sync
  # Imports per-player stats of played games (fantasy score = PIR, +10% on wins) and coach results.
  # A game that fails is skipped and retried on the next sync.
  class GameStats
    def initialize(season_code = Rails.configuration.x.season_code, client: Euroleague::Client.new, reimport: false)
      @season_code = season_code
      @client = client
      @reimport = reimport
    end

    def call
      games = Game.where(season_code: @season_code).played.includes(:home_team, :away_team).order(:starts_at)
      games = games.where(stats_imported: false) unless @reimport
      pending = games.to_a
      failed = pending.reject do |game|
        import(game)
        true
      rescue HttpJson::Error, KeyError, RuntimeError => e
        Rails.logger.warn("[sync] stats for game #{game.game_code} failed: #{e.message}")
        false
      end
      message = "#{pending.size - failed.size} games imported"
      failed.any? ? "#{message}, #{failed.size} failed (#{failed.map(&:game_code).join(', ')})" : message
    end

    def import(game)
      data = @client.boxscore(@season_code, game.game_code)
      Game.transaction do
        data.fetch("Stats").each { |block| import_team(game, block) }
        game.update!(stats_imported: true)
      end
    end

    private

    def import_team(game, block)
      rows = block.fetch("PlayersStats")
      code = rows.map { |row| row["Team"].to_s.strip }.find(&:present?)
      team = game.teams.find { |t| t.code == code } || raise("Unknown team #{code} in game #{game.game_code}")
      won = game.winner == team

      rows.each do |row|
        person = row["Player_ID"].to_s.strip
        seconds = parse_seconds(row["Minutes"])
        next if person.blank? || seconds.zero?

        player = Player.find_or_initialize_by(el_person_code: person)
        player.name = display_name(row["Player"]) if player.name.blank?
        player.team = team
        player.save!
        pir = row["Valuation"].to_i
        PlayerGameStat.find_or_initialize_by(player: player, game: game).update!(
          team: team, opponent_team: game.opponent_of(team), home: game.home?(team), seconds: seconds,
          pir: pir, team_won: won, fantasy_score: PlayerGameStat.fantasy_score(pir: pir, team_won: won)
        )
      end
      import_coach(game, team, block["Coach"])
    end

    def import_coach(game, team, raw_name)
      return if raw_name.blank?

      coach = Player.coaches.find_by(normalized_name: Player.normalize_name(raw_name)) ||
              Player.create!(name: display_name(raw_name), position: "HC", team: team)
      margin = game.margin_for(team)
      CoachGameResult.find_or_initialize_by(player: coach, game: game).update!(
        team: team, margin: margin, fantasy_score: CoachGameResult.fantasy_score(margin: margin, overtime: game.overtime?)
      )
    end

    def display_name(raw)
      raw.to_s.split(",", 2).map(&:strip).reverse.join(" ").split.map(&:capitalize).join(" ")
    end

    def parse_seconds(minutes)
      return 0 unless minutes.to_s.match?(/\A\d+:\d{2}\z/)

      mins, secs = minutes.split(":").map(&:to_i)
      mins * 60 + secs
    end
  end
end
