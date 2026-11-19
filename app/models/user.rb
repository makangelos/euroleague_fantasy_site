# Site accounts. There is no sign-up: the admin account comes from db/seeds.rb.
class User < ApplicationRecord
  has_secure_password
  has_many :sessions, dependent: :destroy

  normalizes :username, with: ->(name) { name.strip.downcase }

  validates :username, presence: true, uniqueness: true
end
