class ApplicationConsumer < Karafka::BaseConsumer
  # Configuration constants
  MAX_TIMELINE_ENTRIES = ENV.fetch("MAX_TIMELINE_ENTRIES", 100).to_i

  def initialize
    super
    @storage = TimelineStorage::Factory.create
  end

  def consume
    messages.each do |message|
      process_message(message)
    end
  end

  private

  def process_message(message)
    payload = message.payload

    Rails.logger.info "[Timeline Service] Processing event: #{payload['event_name']}"

    processing_time = Benchmark.realtime do
      case payload["event_name"]
      when "spell.created"
        process_spell_created(payload)
      when "follow.created"
        process_follow_created(payload)
      when "unfollow.created"
        process_unfollow_created(payload)
      else
        Rails.logger.warn "[Timeline Service] Unknown event name: #{payload['event_name']}"
        return
      end
    end

    instrument_event_processing(payload["event_name"], processing_time)

  rescue StandardError => e
    Rails.logger.error "[Timeline Service] Error processing message: #{e.message}"
    Rails.logger.error e.backtrace.join("\n")
    raise
  end

  # --- Timeline Creation Logic ---

  def process_spell_created(payload)
    creator_id = payload["wizard_id"]
    timestamp = parse_timestamp(payload["timestamp"])
    spell_id = payload["spell_id"] || generate_unique_id(payload)

    Rails.logger.info "[Timeline Service] Processing spell.created for wizard #{creator_id}"

    follower_ids = @storage.get_follower_ids(creator_id)
    process_spell_created_immediate(payload, follower_ids)

    Rails.logger.info "[Timeline Service] Spell created event processed for #{follower_ids.size} followers"
  end

  def process_follow_created(payload)
    follower_id = payload["follower_id"]
    followed_id = payload["followed_id"]
    timestamp = parse_timestamp(payload["timestamp"])
    follow_id = payload["follow_id"] || generate_unique_id(payload)

    Rails.logger.info "[Timeline Service] Processing follow.created: #{follower_id} -> #{followed_id}"

    @storage.add_follower(followed_id, follower_id)

    Rails.logger.info "[Timeline Service] Follow relationship created successfully"
  end

  def process_unfollow_created(payload)
    follower_id = payload["follower_id"]
    followed_id = payload["followed_id"]
    timestamp = parse_timestamp(payload["timestamp"])
    unfollow_id = payload["unfollow_id"] || generate_unique_id(payload)

    Rails.logger.info "[Timeline Service] Processing unfollow.created: #{follower_id} -> #{followed_id}"

    @storage.remove_follower(followed_id, follower_id)

    Rails.logger.info "[Timeline Service] Follow relationship removed successfully"
  end

  # --- Helper Methods ---

  def process_spell_created_immediate(payload, follower_ids)
    creator_id = payload["wizard_id"]
    timestamp = parse_timestamp(payload["timestamp"])
    spell_id = payload["spell_id"] || generate_unique_id(payload)

    # Prepare all timeline entries for batch processing
    entries = []

    # Add to creator's timeline
    creator_entry_key = "spell_created:#{spell_id}:creator"
    creator_message = "You created the spell: #{payload['spell_name']}."

    entries << {
      user_id: creator_id,
      timestamp: timestamp,
      entry_key: creator_entry_key,
      message: creator_message
    }

    # Fan-out to followers
    if follower_ids.any?
      follower_entry_key = "spell_created:#{spell_id}:follower"
      follower_message = "#{payload['wizard_name']} created a new spell: #{payload['spell_name']}."

      follower_ids.each do |follower_id|
        entries << {
          user_id: follower_id,
          timestamp: timestamp,
          entry_key: follower_entry_key,
          message: follower_message
        }
      end
    end

    # Batch add all timeline entries
    @storage.batch_add_timeline_entries(entries)

    # Trim timelines to max entries (do this for each user)
    ([ creator_id ] + follower_ids).uniq.each do |user_id|
      @storage.trim_timeline(user_id, MAX_TIMELINE_ENTRIES)
    end
  end

  def parse_timestamp(timestamp_str)
    Time.parse(timestamp_str).to_i
  rescue ArgumentError => e
    Rails.logger.error "[Timeline Service] Invalid timestamp format: #{timestamp_str}"
    raise ArgumentError, "Invalid timestamp format: #{e.message}"
  end

  def generate_unique_id(payload)
    content = "#{payload['event_name']}_#{payload['wizard_id']}_#{payload['timestamp']}"
    Digest::SHA256.hexdigest(content)[0, 16]
  end

  def instrument_event_processing(event_name, processing_time)
    Rails.logger.info "[Timeline Service] Event #{event_name} processed in #{processing_time.round(3)}s"
  end
end
