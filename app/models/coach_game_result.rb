class CoachGameResult < ApplicationRecord
  belongs_to :player
  belongs_to :game
  belongs_to :team

  # Coach buckets from the official rules (overtime counts as the 1-10 bucket).
  def self.fantasy_score(margin:, overtime: false)
    abs = margin.abs
    if margin.positive?
      overtime || abs <= 10 ? 10 : (abs <= 20 ? 20 : 25)
    else
      overtime || abs <= 10 ? -5 : (abs <= 20 ? -10 : -20)
    end
  end
end
