# frozen_string_literal: true

module TimelineStorage
  class Base
    class NotImplementedError < StandardError; end

    def add_follower(followed_id, follower_id)
      raise NotImplementedError, "Subclasses must implement #add_follower"
    end

    def get_follower_ids(user_id)
      raise NotImplementedError, "Subclasses must implement #get_follower_ids"
    end

    def remove_follower(followed_id, follower_id)
       raise NotImplementedError, "Subclasses must implement #remove_follower"
    end
    # Timeline operations
    def add_timeline_entry(user_id, timestamp, entry_key, message)
      raise NotImplementedError, "Subclasses must implement #add_timeline_entry"
    end

    def get_timeline(user_id, limit = nil)
      raise NotImplementedError, "Subclasses must implement #get_timeline"
    end

    def trim_timeline(user_id, max_entries)
      raise NotImplementedError, "Subclasses must implement #trim_timeline"
    end
    def batch_add_timeline_entries(entries)
    raise NotImplementedError, "Subclasses must implement #batch_add_timeline_entries"
    end
  end
end
