module Sync
  # Decides whether an automatic refresh is due. AutoSyncJob asks every 30 minutes (at :00 and :30).
  # All times are Athens time. A round is played over one or more consecutive game days; its first
  # game day is the one its first game starts on.
  #
  # - Every day: 10:00 and 20:00.
  # - Day before a round's first game day: every 2 hours from 10:00 to 22:00.
  # - A round's first game day: every hour from 09:00, then every 30 minutes in the last 2 hours before
  #   the first game starts.
  # - From a round's first tip-off until the end of its last game day: no refreshes. The official
  #   fantasy site takes hours to finalize the games' data, so refreshes resume the next morning, on
  #   whichever of the rules above fits that day.
  class Timetable
    TIME_ZONE = "Europe/Athens"
    DAILY_HOURS = [ 10, 20 ].freeze
    EVE_HOURS = (10..22).step(2).to_a.freeze
    GAME_DAY_HOURLY_FROM = 9
    GAME_DAY_HALF_HOURLY_FOR = 2.hours # before the first tip-off
    LOOKBACK = 7.days # longer than any round, so the round that is being played is always in view
    LOOKAHEAD = 2.days

    Round = Struct.new(:first_start, :last_date) do
      def first_date = first_start.to_date
    end

    def initialize(games = Game.where(season_code: Rails.configuration.x.season_code))
      @games = games
    end

    def due?(time)
      now = time.in_time_zone(TIME_ZONE)
      rounds = rounds_around(now)
      return false if rounds.any? { |round| now >= round.first_start && now.to_date <= round.last_date }

      if (today = rounds.find { |round| round.first_date == now.to_date })
        return false if now.hour < GAME_DAY_HOURLY_FROM
        return now >= today.first_start - GAME_DAY_HALF_HOURLY_FOR || on_the_hour?(now)
      end
      return EVE_HOURS.include?(now.hour) && on_the_hour?(now) if rounds.any? { |round| round.first_date == now.to_date + 1 }

      DAILY_HOURS.include?(now.hour) && on_the_hour?(now)
    end

    private

    # The rounds played around the given time. A round's games normally fall on consecutive days; a
    # game played apart from them (a postponed one) counts as a round of its own, so that it doesn't
    # stretch its round over the weeks in between.
    def rounds_around(now)
      @games.where(starts_at: (now - LOOKBACK)..(now + LOOKAHEAD)).pluck(:round, :starts_at)
            .group_by(&:first)
            .flat_map { |_, games| consecutive_days(games.map { |_, starts_at| starts_at.in_time_zone(TIME_ZONE) }) }
    end

    def consecutive_days(starts)
      starts.sort.slice_when { |a, b| b.to_date - a.to_date > 1 }
            .map { |block| Round.new(block.first, block.last.to_date) }
    end

    # The job runs at :00 and :30; anything in the first quarter of the hour counts as on the hour.
    def on_the_hour?(time)
      time.min < 15
    end
  end
end
