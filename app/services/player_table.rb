# Builds the rows of the player table.
#
# Status       from the BasketNews injury report (Out/Doubtful -> unavailable, Uncertain -> unsure,
#              anything else or not in the report -> available); status_note = round + comment
# PpC          points per credit: FPA ÷ credits
# FPA          average fantasy points this season (players: PIR, +10% of |PIR| on wins; coaches: margin
#              buckets)
# L5_FPA/L3    FPA over the games the player played among his team's last 5 / 3 games (with imported
#              stats); games he sat out are skipped, so 1 game played of the last 3 = that game's score
# DNP          how many of his team's latest games in a row the player didn't play a minute in (empty
#              for coaches)
# Coaches      a coach card stands for its team: FPA, L5/L3 use the results of all the team's games,
#              whoever was on the bench
# Gameday      D1/D2/D3: which game day of its round the player's next game is on
# OE           how much PIR the next opponent concedes per game vs the EuroLeague average, in %:
#              (opponent's PIR allowed per game ÷ league PIR allowed per game − 1) × 100
# L5_OE/L3_OE  same using only the opponent's last 5 / 3 games (still vs the season league average)
# OPE          opponent positional effect: like OE, but only PIR scored by players of the player's
#              position (G/F/C) against the opponent, vs the league average for that position.
#              Empty for coaches (no court position).
# L5_OPE/L3    same using only the opponent's last 5 / 3 games (still vs the season league average)
class PlayerTable
  CACHE_KEY = "player_table/v8"

  # Keyed by the last successful sync, so a sync run in another process (bin/rails sync:all)
  # invalidates the table even with a per-process cache store.
  def self.cached
    key = [ CACHE_KEY, SyncRun.last_success&.finished_at&.to_f ]
    Rails.cache.fetch(key, expires_in: 1.hour) { new.as_json }
  end

  def initialize(season_code = Rails.configuration.x.season_code)
    @season_code = season_code
  end

  def as_json(*)
    { generated_at: Time.current, updated_at: SyncRun.last_success&.finished_at, league_pir_allowed: league_average&.round(1),
      injuries_published_at: injury_update&.published_at, rows: rows }
  end

  def rows
    players = Player.listed.includes(:team).order(:name).to_a
    players.map do |player|
      history = scores_of(player)
      recent = recent_form(player)
      game = next_game_for(player.team)
      opponent = game&.opponent_of(player.team)
      fpa = average(history.map(&:score))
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
        l5_fpa: average(recent.first(5).compact),
        l3_fpa: average(recent.first(3).compact),
        dnp: player.team && !player.coach? ? recent.take_while(&:nil?).size : nil,
        next_opponent: opponent&.short_name,
        next_opponent_name: opponent&.name,
        next_home: game ? game.home?(player.team) : nil,
        next_date: game&.local_date,
        gameday: gameday(game),
        oe: opponent_effect(opponent, nil),
        l5_oe: opponent_effect(opponent, 5),
        l3_oe: opponent_effect(opponent, 3),
        ope: player.coach? ? nil : positional_effect(opponent, player.position, nil),
        l5_ope: player.coach? ? nil : positional_effect(opponent, player.position, 5),
        l3_ope: player.coach? ? nil : positional_effect(opponent, player.position, 3)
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

  Score = Struct.new(:game_id, :team_id, :score)

  # Every game this season the player took part in. A coach card stands for its team: it gets the
  # result of every game of the coach's current team, whoever was on the bench (a stand-in, or the
  # previous coach before a change).
  def scores_of(player)
    return team_coach_scores[player.team_id] if player.coach?

    player_scores[player.id]
  end

  # { player_id => [Score, ...] } for court players.
  def player_scores
    @player_scores ||= group_scores(PlayerGameStat.joins(:game).merge(season_games)
                                                  .pluck(:player_id, :game_id, :team_id, :fantasy_score))
  end

  # { team_id => [Score, ...] }: the coach result of each of the team's games.
  def team_coach_scores
    @team_coach_scores ||= group_scores(CoachGameResult.joins(:game).merge(season_games)
                                                       .pluck(:team_id, :game_id, :team_id, :fantasy_score))
  end

  def group_scores(rows)
    rows.each_with_object(Hash.new { |h, k| h[k] = [] }) do |(key, game_id, team_id, score), result|
      result[key] << Score.new(game_id, team_id, score.to_f)
    end
  end

  # { team_id => [game ids, newest first] }: the team's games whose stats have been imported.
  def team_games
    @team_games ||= season_games.where(stats_imported: true).order(starts_at: :desc)
                                .pluck(:id, :home_team_id, :away_team_id)
                                .each_with_object(Hash.new { |h, k| h[k] = [] }) do |(id, home, away), result|
                                  result[home] << id
                                  result[away] << id
                                end
  end

  # The player's fantasy score in each of his current team's games, newest first, nil where he didn't
  # play (0 minutes, or not in the squad). Empty without a team.
  def recent_form(player)
    return [] unless player.team_id

    played = scores_of(player).select { |s| s.team_id == player.team_id }.to_h { |s| [ s.game_id, s.score ] }
    team_games[player.team_id].map { |game_id| played[game_id] }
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
  # position of the scoring players, games newest first. Every game the team played is present
  # (missing positions = 0).
  def pir_allowed_by_position
    @pir_allowed_by_position ||= begin
      result = Hash.new { |h, team| h[team] = Hash.new { |g, game| g[game] = Hash.new(0.0) } }
      PlayerGameStat.joins(:game).merge(season_games).order("games.starts_at DESC")
                    .distinct.pluck(:opponent_team_id, :game_id, "games.starts_at")
                    .each { |team_id, game_id, _at| result[team_id][game_id] } # newest first; 0-PIR games count
      PlayerGameStat.joins(:game, :player).merge(season_games).where(players: { position: %w[G F C] })
                    .group(:opponent_team_id, :game_id, "players.position").sum(:pir)
                    .each { |(team_id, game_id, position), pir| result[team_id][game_id][position] = pir.to_f }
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

  def positional_effect(opponent, position, last)
    return nil unless opponent && %w[G F C].include?(position)

    league = league_position_average(position)
    games = pir_allowed_by_position[opponent.id].values.map { |by_position| by_position[position] }
    games = games.first(last) if last
    return nil if games.empty? || league.nil? || !league.positive?

    ((games.sum / games.size / league - 1) * 100).round(1)
  end

  def average(values)
    values.empty? ? nil : (values.sum / values.size).round(1)
  end
end
