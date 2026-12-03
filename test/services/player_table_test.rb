require "test_helper"

class PlayerTableTest < ActiveSupport::TestCase
  setup do
    @a, @b, @c = %w[AAA BBB CCC].map { |code| Team.create!(code: code, tv_code: code, name: code) }
    @scorer = Player.create!(name: "Scorer", team: @a, position: "G", credits: 10, fantasy_player_id: 1)
    @rival = Player.create!(name: "Rival", team: @b, position: "F", credits: 8, fantasy_player_id: 2)
    @third = Player.create!(name: "Third", team: @c, position: "C", credits: 6, fantasy_player_id: 3)
    # Scores newest last: 10, 20, 30, 40, 50, 60 for the scorer.
    6.times do |i|
      game = play(i, @a, @b, home_score: 80, away_score: 70)
      stat(@scorer, game, @a, @b, pir: 10 * (i + 1))
      stat(@rival, game, @b, @a, pir: 5)
    end
    # B also concedes in games against C (C scores 30 PIR each time, A scored 10..60 above).
    2.times do |i|
      game = play(10 + i, @c, @b, home_score: 90, away_score: 60)
      stat(@third, game, @c, @b, pir: 30)
    end
    @next = Game.create!(season_code: "E2026", game_code: 99, round: 9, home_team: @b, away_team: @a, starts_at: 2.days.from_now, local_date: 2.days.from_now.to_date)
  end

  def play(i, home, away, home_score:, away_score:)
    Game.create!(season_code: "E2026", game_code: i + 1, round: i + 1, home_team: home, away_team: away,
                 starts_at: (30 - i).days.ago, played: true, stats_imported: true, home_score: home_score, away_score: away_score)
  end

  def stat(player, game, team, opponent, pir:)
    won = game.winner == team
    PlayerGameStat.create!(player: player, game: game, team: team, opponent_team: opponent, home: game.home?(team),
                           seconds: 1200, pir: pir, team_won: won, fantasy_score: PlayerGameStat.fantasy_score(pir: pir, team_won: won))
  end

  def row(player)
    PlayerTable.new("E2026").rows.find { |r| r[:id] == player.id }
  end

  test "FPA, L5 and L3 averages use the newest games" do
    r = row(@scorer)
    # A won every game: fantasy scores 11, 22, ..., 66 (PIR × 1.1).
    assert_equal 38.5, r[:fpa]
    assert_equal 44.0, r[:l5_fpa]   # 22..66
    assert_equal 55.0, r[:l3_fpa]   # 44, 55, 66
    assert_equal 6, r[:games]
    assert_equal 3.85, r[:ppc] # 38.5 FPA / 10 credits
  end

  test "L5 and L3 FPA use the team's last 5 / 3 games and skip the ones the player sat out" do
    # A plays two newer games (and one whose stats aren't imported yet) without the scorer.
    [ 2, 1 ].each do |days|
      game = Game.create!(season_code: "E2026", game_code: 200 + days, round: 20 + days, home_team: @a, away_team: @c,
                          starts_at: days.days.ago, played: true, stats_imported: true, home_score: 80, away_score: 70)
      stat(@third, game, @c, @a, pir: 1)
    end
    Game.create!(season_code: "E2026", game_code: 210, round: 30, home_team: @c, away_team: @a, starts_at: 1.hour.ago, played: true)

    r = row(@scorer)
    assert_equal 66.0, r[:l3_fpa]   # team's last 3: sat out, sat out, 66
    assert_equal 55.0, r[:l5_fpa]   # team's last 5: 2 sat out, then 66, 55, 44
    assert_equal 38.5, r[:fpa], "the season average still covers every game he played"
    assert_equal 2, r[:dnp]
  end

  test "DNP is 0 when the player played his team's latest game, and counts every game if he never played" do
    assert_equal 0, row(@scorer)[:dnp]
    newcomer = Player.create!(name: "Newcomer", team: @a, position: "C", credits: 4, fantasy_player_id: 5)
    r = row(newcomer)
    assert_equal 6, r[:dnp]
    assert_nil r[:l3_fpa]
  end

  test "a coach card gets every result of its team, whoever was on the bench, and no DNP" do
    banchi = Player.create!(name: "Coach A", team: @a, position: "HC", credits: 7, fantasy_player_id: 7)
    stand_in = Player.create!(name: "Stand In", team: @a, position: "HC") # not in the fantasy list
    Game.where(home_team: @a).order(:starts_at).each_with_index do |game, i|
      CoachGameResult.create!(player: i == 5 ? stand_in : banchi, game: game, team: @a, margin: 10, fantasy_score: 10)
    end

    r = row(banchi)
    assert_equal 6, r[:games], "the stand-in's game (the latest) counts for the listed coach"
    assert_equal 10.0, r[:l3_fpa]
    assert_nil r[:dnp]
  end

  test "next opponent and home/away come from the team's next unplayed game" do
    r = row(@scorer)
    assert_equal "BBB", r[:next_opponent]
    assert_equal false, r[:next_home]
    assert_equal true, row(@rival)[:next_home]
  end

  test "OE compares the opponent's PIR allowed per game with the league average" do
    # B conceded per game: 10,20,30,40,50,60 (vs A) and 30,30 (vs C), newest first: 30,30,60,50,40,30,20,10.
    # A conceded 5 per game (6 games). League average over all 14 team-games = (210 + 60 + 30) / 14.
    league = 300.0 / 14
    expected = ->(values) { ((values.sum.to_f / values.size / league - 1) * 100).round(1) }
    r = row(@scorer)
    assert_equal expected.call([ 10, 20, 30, 40, 50, 60, 30, 30 ]), r[:oe]
    assert_equal expected.call([ 30, 30, 60, 50, 40 ]), r[:l5_oe]
    assert_equal expected.call([ 30, 30, 60 ]), r[:l3_oe]
    assert_operator r[:oe], :>, 0, "B concedes more than average"
    assert_operator row(@rival)[:oe], :<, 0, "A concedes less than average"
  end

  test "coaches get OE but no positional effect" do
    coach = Player.create!(name: "Coach A", team: @a, position: "HC", credits: 7, fantasy_player_id: 4)
    r = row(coach)
    assert_equal row(@scorer)[:oe], r[:oe]
    assert_nil r[:ope]
  end

  test "OPE compares PIR conceded to the player's position with the league average for it" do
    # Guards (the scorer) scored 10..60 against B in 6 games; B's other 2 games (vs C) had no guards → 0.
    # League guard average over all 14 team-games: (210 + 0) / 14 = 15. B: 210 / 8 = 26.25 → +75%.
    assert_equal 75.0, row(@scorer)[:ope]
    # Forwards (the rival) scored 5 per game against A, the only forward PIR in the league: 30 / 14.
    # A conceded 30 / 6 = 5 → (5 / (30 / 14) − 1) × 100.
    assert_equal ((5 / (30.0 / 14) - 1) * 100).round(1), row(@rival)[:ope]
  end

  test "L5 and L3 OPE use only the opponent's last 5 / 3 games" do
    # Guard PIR B conceded, newest first: 0, 0 (vs C), then 60, 50, 40 (vs A). League guard average: 15.
    r = row(@scorer)
    assert_equal 100.0, r[:l5_ope]  # (0 + 0 + 60 + 50 + 40) / 5 = 30
    assert_equal 33.3, r[:l3_ope]   # (0 + 0 + 60) / 3 = 20
    assert_nil row(Player.create!(name: "Coach A", team: @a, position: "HC", credits: 7, fantasy_player_id: 6))[:l5_ope]
  end

  test "gameday is the position of the next game's date within its round" do
    d = Team.create!(code: "DDD", tv_code: "DDD", name: "DDD")
    Game.create!(season_code: "E2026", game_code: 100, round: 9, home_team: @c, away_team: d,
                 starts_at: 3.days.from_now, local_date: 3.days.from_now.to_date)

    assert_equal "D1", row(@scorer)[:gameday]
    assert_equal "D1", row(@rival)[:gameday]
    assert_equal "D2", row(@third)[:gameday]
  end

  test "without an imported injury report, status falls back to the fantasy app's flags" do
    assert_equal "available", @scorer.status(injury_report: false)
    @scorer.update!(probability_of_playing: 0.5)
    assert_equal "unsure", @scorer.status(injury_report: false)
    @scorer.update!(injured: true)
    assert_equal "unavailable", @scorer.status(injury_report: false)
    assert_equal "unavailable", row(@scorer)[:status]
  end

  test "once the injury report is imported, it decides the status" do
    @scorer.update!(injured: true, injury_status: "Uncertain", injury_round: "Round 9", injury_note: "Knee")
    SourceUpdate.record!(SourceUpdate::INJURIES, published_at: 1.hour.ago)
    r = row(@scorer)
    assert_equal "unsure", r[:status]
    assert_equal "Uncertain · Round 9: Knee", r[:status_note]
    assert_equal "available", row(@rival)[:status]
  end
end
