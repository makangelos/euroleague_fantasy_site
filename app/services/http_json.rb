require "net/http"
require "json"

# Minimal JSON-over-HTTP helper with retries and a polite pause between requests.
class HttpJson
  class Error < StandardError
    attr_reader :status, :retry_after

    def initialize(message, status: nil, retry_after: nil)
      super(message)
      @status = status
      @retry_after = retry_after
    end
  end

  # The server answered 200 but not with JSON (api-live sometimes sends XML for the same request).
  class NotJson < Error; end

  RETRYABLE = [ 429, 500, 502, 503, 504 ].freeze

  def initialize(base_url, headers: {}, pause: 0.0, retries: 5)
    @base_url = base_url
    @headers = { "Accept" => "application/json", "User-Agent" => "euroleague-fantasy-site" }.merge(headers)
    @pause = pause
    @retries = retries
  end

  def get(path, params = {})
    uri = URI(@base_url + path)
    query = params.compact
    uri.query = URI.encode_www_form(query) if query.any?

    attempts = 0
    begin
      attempts += 1
      response = Net::HTTP.start(uri.host, uri.port, use_ssl: uri.scheme == "https", open_timeout: 10, read_timeout: 30) do |http|
        request = Net::HTTP::Get.new(uri)
        @headers.each { |key, value| request[key] = value }
        http.request(request)
      end
      status = response.code.to_i
      if RETRYABLE.include?(status)
        raise Error.new("HTTP #{status} for #{uri.path}", status: status, retry_after: response["Retry-After"]&.to_i)
      end
      raise Error.new("HTTP #{status} for #{uri.path}: #{response.body.to_s[0, 200]}", status: status) unless status.between?(200, 299)

      sleep(@pause) if @pause.positive?
      begin
        JSON.parse(response.body)
      rescue JSON::ParserError
        raise NotJson.new("Non-JSON response (#{response['Content-Type']}) for #{uri.path}", status: status)
      end
    rescue Error => e
      raise unless RETRYABLE.include?(e.status) && attempts <= @retries

      # Rate limited: honour Retry-After, otherwise back off generously.
      sleep(e.status == 429 ? [ e.retry_after.to_i, 15 * attempts ].max : 2**attempts)
      retry
    rescue Net::OpenTimeout, Net::ReadTimeout, Errno::ECONNRESET, SocketError => e
      raise Error, "#{e.class} for #{uri.path}" if attempts > @retries

      sleep(2**attempts)
      retry
    end
  end
end
