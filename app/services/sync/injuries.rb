module Sync
  # Applies the BasketNews injury report to players: every listed player gets the report's status,
  # round and note, everyone else is cleared (= available).
  class Injuries
    def initialize(report: nil)
      @report = report
    end

    def call
      report = @report || Basketnews::InjuryReport.fetch
      teams = Team.all.to_a
      matched = []
      unmatched = []

      Player.transaction do
        Player.where.not(injury_status: nil).update_all(injury_status: nil, injury_round: nil, injury_note: nil)
        report.entries.each do |entry|
          player = find_player(team_for(teams, entry.team), entry.player)
          if player
            player.update!(injury_status: entry.status, injury_round: entry.round, injury_note: entry.note)
            matched << player
          else
            unmatched << "#{entry.player} (#{entry.team})"
          end
        end
        SourceUpdate.record!(SourceUpdate::INJURIES, published_at: report.published_at)
      end
      Rails.logger.info("[sync] injury report entries not in the fantasy list: #{unmatched.join(', ')}") if unmatched.any?
      "#{report.entries.size} entries, #{matched.size} matched, #{unmatched.size} not in the fantasy list"
    end

    private

    # Team names differ slightly between sites (sponsors); pick the team sharing the most words.
    def team_for(teams, name)
      words = words(name)
      best = teams.max_by { |team| (words(team.name) & words).size }
      best if best && (words(best.name) & words).any?
    end

    def words(name)
      I18n.transliterate(name.to_s).downcase.gsub(/[^a-z ]/, " ").split - %w[basketball basket fc bc]
    end

    # Full name, else unique last name in the team, else initial + last name ("P.J. Dozier", "D. Karutasu").
    def find_player(team, raw_name)
      return nil unless team

      full = Player.normalize_name(raw_name.tr(".", " "))
      scope = Player.listed.where(team: team)
      exact = scope.find_by(normalized_name: full)
      return exact if exact

      same_last = scope.select { |player| player.normalized_name.split.last == full.split.last }
      return same_last.first if same_last.one?

      same_last.find { |player| player.normalized_name.start_with?(full[0].to_s) }
    end
  end
end
