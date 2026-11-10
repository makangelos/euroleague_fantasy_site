require "net/http"

module Basketnews
  # Reads BasketNews' "EuroLeague Injury Report (updated daily)" article: one table with a row per
  # team followed by rows of [position, player, status, round, comments].
  class InjuryReport
    URL = "https://basketnews.com/news-212393-euroleague-injury-report-updated.html"
    USER_AGENT = "Mozilla/5.0 (X11; Linux x86_64) euroleague-fantasy-site"

    Entry = Struct.new(:team, :position, :player, :status, :round, :note, keyword_init: true)

    class Error < StandardError; end

    attr_reader :entries, :published_at

    def self.fetch(url: URL)
      uri = URI(url)
      response = Net::HTTP.start(uri.host, uri.port, use_ssl: true, open_timeout: 10, read_timeout: 30) do |http|
        http.request(Net::HTTP::Get.new(uri, "User-Agent" => USER_AGENT, "Accept" => "text/html"))
      end
      raise Error, "HTTP #{response.code} for #{uri}" unless response.is_a?(Net::HTTPSuccess)

      parse(response.body.force_encoding("UTF-8"))
    end

    def self.parse(html)
      new(Nokogiri::HTML(html))
    end

    def initialize(document)
      @entries = []
      team = nil
      rows = document.css("tr")
      rows.each do |row|
        if row["class"].to_s.include?("injury_reports__team-row")
          team = row.at_css("a")&.text&.squish || row.text.squish
          next
        end
        cells = row.css("td")
        next unless team && cells.size == 5

        texts = cells.map { |cell| cell.text.squish }
        next if texts[1].blank?

        @entries << Entry.new(team: team, position: texts[0], player: texts[1],
                              status: cells[2].at_css(".player-status")&.text&.squish.presence || texts[2],
                              round: texts[3], note: texts[4])
      end
      raise Error, "No injury table found (page layout changed?)" if @entries.empty?

      timestamp = document.at_css(".date[data-time]")&.[]("data-time")
      @published_at = Time.zone.at(timestamp.to_i) if timestamp.to_s.match?(/\A\d+\z/)
    end
  end
end
