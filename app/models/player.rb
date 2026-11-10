class Player < ApplicationRecord
  POSITIONS = %w[G F C HC].freeze
  NAME_SUFFIXES = %w[jr sr ii iii iv v].freeze

  belongs_to :team, optional: true
  has_many :player_game_stats, dependent: :destroy
  has_many :coach_game_results, dependent: :destroy

  validates :name, :normalized_name, presence: true
  validates :position, inclusion: { in: POSITIONS }, allow_nil: true

  before_validation { self.normalized_name = self.class.normalize_name(name) if name.present? }

  scope :listed, -> { where(active: true).where.not(credits: nil) }
  scope :coaches, -> { where(position: "HC") }

  # "MOTLEY, JOHNATHAN" / "Johnathan Motley Jr." -> "johnathan motley"
  def self.normalize_name(raw)
    name = raw.to_s.strip
    name = name.split(",", 2).map(&:strip).reverse.join(" ") if name.include?(",")
    words = I18n.transliterate(name).downcase.gsub(/[^a-z ]/, " ").split
    words.reject { |word| NAME_SUFFIXES.include?(word) }.join(" ")
  end

  def coach?
    position == "HC"
  end

  # BasketNews injury report status -> table status. Players not in the report are available.
  INJURY_STATUSES = {
    "out" => "unavailable", "doubtful" => "unavailable",
    "uncertain" => "unsure",
    "ready" => "available", "expected" => "available"
  }.freeze

  # From the BasketNews injury report once it has been imported; before that, the fantasy game's
  # own injury flag and probability of playing.
  def status(injury_report: true)
    return INJURY_STATUSES.fetch(injury_status.to_s.downcase, injury_status.present? ? "unsure" : "available") if injury_report

    return "unavailable" if injured? || probability_of_playing&.zero?
    return "unsure" if probability_of_playing && probability_of_playing < 1

    "available"
  end

  # "Out · Round 11-14: oblique muscle tear ..." for the status tooltip.
  def injury_summary
    return nil if injury_status.blank?

    [ [ injury_status, injury_round.presence ].compact.join(" · "), injury_note.presence ].compact.join(": ")
  end

  # Moves everything recorded for a duplicate row of the same person onto this player.
  def absorb!(other)
    transaction do
      { PlayerGameStat => :game_id, CoachGameResult => :game_id }.each do |model, key|
        model.where(player_id: other.id, key => model.where(player_id: id).select(key)).delete_all
        model.where(player_id: other.id).update_all(player_id: id)
      end
      code = other.el_person_code
      other.reload.destroy!
      update!(el_person_code: el_person_code || code)
    end
  end
end
