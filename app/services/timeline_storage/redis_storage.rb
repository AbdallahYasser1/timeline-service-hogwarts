module TimelineStorage
  class RedisStorage < Base
    def initialize(redis_url = nil)
      @redis ||= Redis.new(url: redis_url || ENV.fetch("REDIS_URL", "redis://localhost:6379/0"))
      @ttl = ENV.fetch("REDIS_KEY_TTL", 30.days.to_i).to_i
    end


  def add_follower(followed_id, follower_id)
    @redis.pipelined do |pipeline|
      pipeline.sadd("followers_of:#{followed_id}", follower_id)
      pipeline.sadd("following:#{follower_id}", followed_id)
    end
  end

  def remove_follower(followed_id, follower_id)
    @redis.pipelined do |pipeline|
      pipeline.srem("followers_of:#{followed_id}", follower_id)
      pipeline.srem("following:#{follower_id}", followed_id)
    end
  end

  def get_follower_ids(user_id)
    @redis.smembers("followers_of:#{user_id}")
  end

  def add_timeline_entry(user_id, timestamp, entry_key, message)
    timeline_key = "timeline:#{user_id}"

    @redis.pipelined do |pipeline|
      # Store the message
      pipeline.hset("timeline_entries", entry_key, message)
      pipeline.expire("timeline_entries", @ttl)

      # Add to timeline
      pipeline.zadd(timeline_key, timestamp, entry_key)
      pipeline.expire(timeline_key, @ttl)
    end
  end
 def batch_add_timeline_entries(entries)
    @redis.pipelined do |pipeline|
      entries.each do |entry|
        timeline_key = "timeline:#{entry[:user_id]}"

        # Store message
        pipeline.hset("timeline_entries", entry[:entry_key], entry[:message])

        # Add to timeline
        pipeline.zadd(timeline_key, entry[:timestamp], entry[:entry_key])

        # Set TTLs
        pipeline.expire("timeline_entries", @ttl)
        pipeline.expire(timeline_key, @ttl)
      end
    end
  end
  def get_timeline(user_id, limit = 100)
    timeline_key = "timeline:#{user_id}"

    # Get timeline entries (most recent first)
    entries = @redis.zrevrange(timeline_key, 0, limit - 1, with_scores: true)

    return [] if entries.empty?

    # Get entry keys and fetch messages
    entry_keys = entries.map(&:first)
    Rails.logger.info "Found timeline keys for #{timeline_key}: #{entry_keys.inspect}"

    messages = @redis.hmget("timeline_entries", *entry_keys)
    Rails.logger.info "HMGET results (messages): #{messages.inspect}" # Also log this!

    # Build response
    entries.zip(messages).map do |entry_data, message|
      entry_key, timestamp = entry_data
      {
        id: entry_key,
        message: message || "Content unavailable",
        timestamp: timestamp.to_i,
        created_at: Time.at(timestamp.to_i).strftime("%Y-%m-%d %H:%M:%S")
      }
    end
  end

  def trim_timeline(user_id, max_entries)
    timeline_key = "timeline:#{user_id}"
    @redis.zremrangebyrank(timeline_key, 0, -(max_entries + 1))
  end
  end
end
