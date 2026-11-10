class Team < ApplicationRecord
  has_many :players, dependent: :nullify

  validates :code, :name, presence: true
  validates :code, uniqueness: true

  def short_name
    tv_code.presence || code
  end
end
