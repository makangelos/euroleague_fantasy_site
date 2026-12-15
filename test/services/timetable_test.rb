require "test_helper"

class TimetableTest < ActiveSupport::TestCase
  ZONE = Sync::Timetable::TIME_ZONE

  setup do
    @home = Team.create!(code: "AAA", name: "Team A")
    @away = Team.create!(code: "BBB", name: "Team B")
    # Round 13 is played on Thursday 2026-11-26 (19:00 and 21:30 Athens) and Friday 2026-11-27 (20:00).
    # Wednesday is the eve of its first game day; Tuesday and Saturday are quiet.
    game_at("2026-11-26 19:00", 13)
    game_at("2026-11-26 21:30", 13)
    game_at("2026-11-27 20:00", 13)
  end

  test "quiet day: only 10:00 and 20:00" do
    assert_equal %w[10:00 20:00], due_times("2026-11-24")
  end

  test "day before a round's first game day: every 2 hours from 10:00 to 22:00" do
    assert_equal %w[10:00 12:00 14:00 16:00 18:00 20:00 22:00], due_times("2026-11-25")
  end

  test "a round's first game day: hourly from 09:00, half-hourly in the 2 hours before the first tip-off, then nothing" do
    expected = %w[09:00 10:00 11:00 12:00 13:00 14:00 15:00 16:00 17:00 17:30 18:00 18:30]
    assert_equal expected, due_times("2026-11-26")
  end

  test "the half-hourly refreshes follow the first tip-off, even off the hour" do
    game_at("2026-11-28 20:45", 14)
    expected = %w[09:00 10:00 11:00 12:00 13:00 14:00 15:00 16:00 17:00 18:00 19:00 19:30 20:00 20:30]
    assert_equal expected, due_times("2026-11-28")
  end

  test "no refreshes on the round's later game days" do
    assert_empty due_times("2026-11-27")
  end

  test "after the round's last game day, refreshes resume the next morning" do
    assert_equal %w[10:00 20:00], due_times("2026-11-28")
  end

  test "when the next round starts the morning after, refreshes resume on its game-day rules" do
    game_at("2026-11-28 18:00", 14)
    assert_empty due_times("2026-11-27"), "the eve of round 14 falls inside round 13"
    saturday = due_times("2026-11-28")
    assert_equal "09:00", saturday.first
    assert_equal "17:30", saturday.last
  end

  test "a postponed game doesn't stretch its round over the days in between" do
    game_at("2026-12-02 20:30", 13)
    assert_equal %w[10:00 20:00], due_times("2026-11-28")
    assert_equal %w[10:00 12:00 14:00 16:00 18:00 20:00 22:00], due_times("2026-12-01")
    assert_equal "20:00", due_times("2026-12-02").last
  end

  test "a late run catches up on the refresh it missed, once" do
    timetable = Sync::Timetable.new
    athens = Time.find_zone(ZONE)
    assert timetable.due_since?(athens.parse("2026-11-24 09:00"), athens.parse("2026-11-24 10:47"))
    refute timetable.due_since?(athens.parse("2026-11-24 10:47"), athens.parse("2026-11-24 13:30"))
    assert timetable.due_since?(nil, athens.parse("2026-11-24 13:30")), "never synced: the 10:00 refresh is still owed"
  end

  test "no catching up into a round's no-refresh window" do
    timetable = Sync::Timetable.new
    athens = Time.find_zone(ZONE)
    assert timetable.due_since?(athens.parse("2026-11-26 17:00"), athens.parse("2026-11-26 18:55")), "before tip-off: catches up"
    refute timetable.due_since?(athens.parse("2026-11-26 18:00"), athens.parse("2026-11-26 19:10")), "after tip-off: 18:30 is skipped"
    refute timetable.due_since?(athens.parse("2026-11-26 18:40"), athens.parse("2026-11-27 23:30"))
    refute timetable.due_since?(athens.parse("2026-11-26 18:00"), athens.parse("2026-11-27 09:43")),
           "the missed 18:30 refresh isn't made up the next morning, while the round is still being played"
  end

  private

  def game_at(local, round)
    @code = (@code || 0) + 1
    Game.create!(season_code: Rails.configuration.x.season_code, game_code: @code, round: round,
                 home_team: @home, away_team: @away, starts_at: Time.find_zone(ZONE).parse(local))
  end

  # "HH:MM" of every :00/:30 tick on the given Athens date at which a refresh is due.
  def due_times(date)
    start = Time.find_zone(ZONE).parse("#{date} 00:00")
    timetable = Sync::Timetable.new
    (0...48).map { |i| start + i * 30.minutes }.select { |t| timetable.due?(t) }.map { |t| t.strftime("%H:%M") }
  end
end
