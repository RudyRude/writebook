# frozen_string_literal: true

# Configure Redis connection
redis_config = {
  url: ENV.fetch('REDIS_URL') { 'redis://localhost:6379/1' },
  timeout: 1
}

# Create a Redis connection pool
$redis = Redis.new(redis_config)

# Add a convenience method to access Redis from anywhere
class Redis
  def self.current
    $redis
  end
end