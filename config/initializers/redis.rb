REDIS_CONFIG = {
  url: ENV.fetch("REDIS_URL", "redis://localhost:6379/0"),
  timeout: 5.0,
  connect_timeout: 5.0,
  read_timeout: 5.0,
  write_timeout: 5.0
}

# Global Redis connection
$redis = Redis.new(REDIS_CONFIG)

# Connection pool for thread safety (recommended for production)
REDIS_POOL = ConnectionPool.new(size: 10, timeout: 5) do
  Redis.new(REDIS_CONFIG)
end
