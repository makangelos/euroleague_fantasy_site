# Builds the rows of the player table.
#
# Status       from the BasketNews injury report (Out/Doubtful -> unavailable, Uncertain -> unsure,
#              anything else or not in the report -> available); status_note = round + comment
# PpC          points per credit: FPA ÷ credits
# FPA          average fantasy points this season (players: PIR, +10% of |PIR| on wins; coaches: margin
#              buckets)
# L5_FPA/L3    same over the player's last 5 / 3 games
# Gameday      D1/D2/D3: which game day of its round the player's next game is on
# OE           how much PIR the next opponent concedes per game vs the EuroLeague average, in %:
#              (opponent's PIR allowed per game ÷ league PIR allowed per game − 1) × 100
# L5_OE/L3_OE  same using only the opponent's last 5 / 3 games (still vs the season league average)
# OPE          opponent positional effect: like OE, but only PIR scored by players of the player's
#              position (G/F/C) against the opponent, vs the league average for that position.
#              Empty for coaches (no court position).
class PlayerTable
  CACHE_KEY = "player_table/v5"

  # Keyed by the last successful sync, so a sync run in another process (the job worker)
  # invalidates the table even with a per-process cache store.
  def self.cached
    key = [ CACHE_KEY, SyncRun.last_success&.finished_at&.to_f ]
    Rails.cache.fetch(key, expires_in: 1.hour) { new.as_json }
  end

  def initialize(season_code = Rails.configuration.x.season_code)
    @season_code = season_code
  end

  def as_json(*)
    { generated_at: Time.current, league_pir_allowed: league_average&.round(1),
      injuries_published_at: injury_update&.published_at, rows: rows }
  end

  def rows
    players = Player.listed.includes(:team).order(:name).to_a
    scores = player_scores
    players.map do |player|
      history = scores[player.id] || []
      game = next_game_for(player.team)
      opponent = game&.opponent_of(player.team)
      fpa = average(history)
      {
        id: player.id,
        name: player.name,
        position: player.position,
        team: player.team&.short_name,
        team_name: player.team&.name,
        credits: player.credits&.to_f,
        status: player.status(injury_report: injury_update.present?),
        status_note: injury_update ? player.injury_summary : fantasy_note(player),
        games: history.size,
        ppc: fpa && player.credits.to_f.positive? ? (fpa / player.credits.to_f).round(2) : nil,
        fpa: fpa,
        l5_fpa: average(history.first(5)),
        l3_fpa: average(history.first(3)),
        next_opponent: opponent&.short_name,
        next_opponent_name: opponent&.name,
        next_home: game ? game.home?(player.team) : nil,
        next_date: game&.local_date,
        gameday: gameday(game),
        oe: opponent_effect(opponent, nil),
        l5_oe: opponent_effect(opponent, 5),
        l3_oe: opponent_effect(opponent, 3),
        ope: player.coach? ? nil : positional_effect(opponent, player.position)
      }
    end
  end

  private

  # Status comes from the BasketNews injury report once it has been imported at least once.
  def injury_update
    return @injury_update if defined?(@injury_update)

    @injury_update = SourceUpdate.for(SourceUpdate::INJURIES)
  end

  def fantasy_note(player)
    "Fantasy app: #{(player.probability_of_playing.to_f * 100).round}% probability of playing" if player.probability_of_playing
  end

  def season_games
    Game.where(season_code: @season_code)
  end

  # { player_id => [fantasy scores, newest first] } for players and coaches.
  def player_scores
    player_rows = PlayerGameStat.joins(:game).merge(season_games).order("games.starts_at DESC")
                                .pluck(:player_id, :fantasy_score)
    coach_rows = CoachGameResult.joins(:game).merge(season_games).order("games.starts_at DESC")
                                .pluck(:player_id, :fantasy_score)
    (player_rows + coach_rows).each_with_object(Hash.new { |h, k| h[k] = [] }) do |(id, score), result|
      result[id] << score.to_f
    end
  end

  def next_game_for(team)
    return nil unless team

    @next_games ||= season_games.upcoming.includes(:home_team, :away_team).to_a
    @next_games.find { |game| game.home_team_id == team.id || game.away_team_id == team.id }
  end

  # "D1", "D2", ... = position of the game's date among the game days of its round.
  def gameday(game)
    return nil unless game&.local_date

    @round_days ||= season_games.where.not(local_date: nil).distinct.pluck(:round, :local_date)
                                .group_by(&:first).transform_values { |rows| rows.map(&:last).sort }
    index = @round_days.fetch(game.round, []).index(game.local_date)
    index && "D#{index + 1}"
  end

  # { team_id => [PIR allowed per game, newest first] }
  def pir_allowed
    @pir_allowed ||= PlayerGameStat.joins(:game).merge(season_games)
                                   .group(:opponent_team_id, :game_id, "games.starts_at")
                                   .order("games.starts_at DESC").sum(:pir)
                                   .each_with_object(Hash.new { |h, k| h[k] = [] }) do |((team_id, _game, _at), pir), result|
                                     result[team_id] << pir.to_f
                                   end
  end

  def league_average
    @league_average ||= begin
      all = pir_allowed.values.flatten
      all.empty? ? nil : all.sum / all.size
    end
  end

  def opponent_effect(opponent, last)
    return nil unless opponent && league_average&.positive?

    games = pir_allowed[opponent.id]
    games = games.first(last) if last
    return nil if games.empty?

    ((games.sum / games.size / league_average - 1) * 100).round(1)
  end

  # { team_id => { game_id => { "G" => PIR, "F" => PIR, "C" => PIR } } }: PIR conceded per game by
  # position of the scoring players. Every game the team played is present (missing positions = 0).
  def pir_allowed_by_position
    @pir_allowed_by_position ||= begin
      result = Hash.new { |h, team| h[team] = Hash.new { |g, game| g[game] = Hash.new(0.0) } }
      PlayerGameStat.joins(:game, :player).merge(season_games).where(players: { position: %w[G F C] })
                    .group(:opponent_team_id, :game_id, "players.position").sum(:pir)
                    .each { |(team_id, game_id, position), pir| result[team_id][game_id][position] = pir.to_f }
      team_games = PlayerGameStat.joins(:game).merge(season_games).distinct.pluck(:opponent_team_id, :game_id)
      team_games.each { |team_id, game_id| result[team_id][game_id] } # touch so 0-PIR games count
      result
    end
  end

  def league_position_average(position)
    @league_position_average ||= {}
    @league_position_average[position] ||= begin
      values = pir_allowed_by_position.values.flat_map { |games| games.values.map { |by_position| by_position[position] } }
      values.empty? ? nil : values.sum / values.size
    end
  end

  def positional_effect(opponent, position)
    return nil unless opponent && %w[G F C].include?(position)

    league = league_position_average(position)
    games = pir_allowed_by_position[opponent.id].values.map { |by_position| by_position[position] }
    return nil if games.empty? || league.nil? || !league.positive?

    ((games.sum / games.size / league - 1) * 100).round(1)
  end

  def average(values)
    values.empty? ? nil : (values.sum / values.size).round(1)
  end
end
