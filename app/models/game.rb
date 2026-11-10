class Game < ApplicationRecord
  belongs_to :home_team, class_name: "Team"
  belongs_to :away_team, class_name: "Team"
  has_many :player_game_stats, dependent: :destroy
  has_many :coach_game_results, dependent: :destroy

  scope :current_season, -> { where(season_code: Rails.configuration.x.season_code) }
  scope :played, -> { where(played: true) }
  scope :upcoming, -> { where(played: false).where("starts_at > ?", 3.hours.ago).order(:starts_at) }

  def teams
    [ home_team, away_team ]
  end

  def home?(team)
    team.id == home_team_id
  end

  def opponent_of(team)
    home?(team) ? away_team : home_team
  end

  def margin_for(team)
    home?(team) ? home_score - away_score : away_score - home_score
  end

  def winner
    home_score > away_score ? home_team : away_team if played?
  end
end
