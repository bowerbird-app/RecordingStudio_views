# frozen_string_literal: true

module RecordingStudioViews
  # Request checks that run before a collector beacon is accepted.
  class IngestRequest
    def initialize(request)
      @request = request
    end

    def rejection
      return :method unless @request.post?
      return :content_type unless json_content?
      return :payload_size if oversized?
      return :origin unless same_origin?
      return :fetch_site unless fetch_site_allowed?

      nil
    end

    private

    def fetch_site_allowed?
      site = @request.get_header("HTTP_SEC_FETCH_SITE").to_s
      site.empty? || site == "same-origin"
    end

    def json_content?
      content_type = @request.media_type.to_s
      content_type == "application/json" || content_type.end_with?("+json")
    end

    def oversized?
      length = @request.content_length.to_i
      length > Configuration::MAX_PAYLOAD_BYTES
    end

    def same_origin?
      origin = @request.get_header("HTTP_ORIGIN").presence || @request.get_header("HTTP_REFERER")
      return false if origin.blank?

      uri = URI.parse(origin)
      uri.host == @request.host && normalized_port(uri) == @request.port
    rescue URI::InvalidURIError
      false
    end

    def normalized_port(uri)
      uri.port || (uri.scheme == "https" ? 443 : 80)
    end
  end
end
