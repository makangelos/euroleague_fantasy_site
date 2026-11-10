class SourceUpdate < ApplicationRecord
  INJURIES = "basketnews_injuries"

  def self.record!(source, published_at:)
    find_or_initialize_by(source: source).update!(published_at: published_at, fetched_at: Time.current)
  end

  def self.for(source)
    find_by(source: source)
  end
end
