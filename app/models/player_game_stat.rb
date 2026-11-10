class PlayerGameStat < ApplicationRecord
  belongs_to :player
  belongs_to :game
  belongs_to :team
  belongs_to :opponent_team, class_name: "Team"

  # Fantasy score = PIR, +10% of |PIR| when the player's team wins (so -1 PIR on a win is -0.9).
  def self.fantasy_score(pir:, team_won:)
    (team_won ? pir + pir.abs * 0.1 : pir).round(2)
  end
end
