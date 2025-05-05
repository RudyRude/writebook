# frozen_string_literal: true

require 'vcr'

VCR.configure do |config|
  config.cassette_library_dir = 'spec/vcr_cassettes'
  config.hook_into :webmock
  config.configure_rspec_metadata!
  
  # Don't record sensitive information
  config.filter_sensitive_data('<API_KEY>') { ENV['API_KEY'] }
  
  # Ignore localhost requests (useful for system tests)
  config.ignore_localhost = true
  
  # Allow certain hosts to make real requests
  # config.allow_http_connections_when_no_cassette = false
  
  # Configure how cassettes are recorded
  config.default_cassette_options = {
    record: :once,
    match_requests_on: [:method, :uri, :body],
    allow_playback_repeats: true
  }
end

# Helper method to use VCR in tests
def with_vcr(cassette_name, &block)
  VCR.use_cassette(cassette_name) do
    yield
  end
end