require "test_helper"

class InjuriesTest < ActiveSupport::TestCase
  setup do
    a = Team.create!(code: "AAA", tv_code: "AAA", name: "Team AAA Old Sponsor")
    b = Team.create!(code: "BBB", tv_code: "BBB", name: "Team BBB")
    @guard = Player.create!(name: "John Guard", team: a, position: "G", credits: 10)
    @forward = Player.create!(name: "Frank Forward", team: a, position: "F", credits: 9)
    @doubt = Player.create!(name: "Bob Doubt", team: b, position: "G", credits: 5)
    @ready = Player.create!(name: "Rita Ready", team: b, position: "G", credits: 5)
    @healthy = Player.create!(name: "Healthy Henry", team: b, position: "C", credits: 6, injury_status: "Out")
    @report = Basketnews::InjuryReport.parse(fixture_json("basketnews_injury_report.html"))
  end

  test "parses team, player, status, round and note" do
    assert_equal 5, @report.entries.size
    first = @report.entries.first
    assert_equal [ "Team AAA Sponsor", "SG", "John Guard", "Out", "Round 11-14", "Muscle tear, three weeks" ],
                 first.to_h.values_at(:team, :position, :player, :status, :round, :note)
    assert_equal Time.zone.at(1794254547), @report.published_at
  end

  test "maps statuses, matches initials, and clears players no longer in the report" do
    message = Sync::Injuries.new(report: @report).call

    assert_equal "unavailable", @guard.reload.status
    assert_equal "Out · Round 11-14: Muscle tear, three weeks", @guard.injury_summary
    assert_equal "unsure", @forward.reload.status, "F. Forward matches Frank Forward"
    assert_equal "unavailable", @doubt.reload.status
    assert_equal "available", @ready.reload.status
    assert_equal "available", @healthy.reload.status
    assert_nil @healthy.injury_status
    assert_match "4 matched, 1 not in the fantasy list", message
    assert_equal Time.zone.at(1794254547), SourceUpdate.for(SourceUpdate::INJURIES).published_at
  end

  test "a page without the table raises instead of clearing everyone" do
    assert_raises(Basketnews::InjuryReport::Error) { Basketnews::InjuryReport.parse("<html><body>maintenance</body></html>") }
  end
end
