# frozen_string_literal: true

module TimelineStorage
  class Factory
    def self.create(type = nil)
      storage_type = type || ENV.fetch("TIMELINE_STORAGE", "redis")

      case storage_type.downcase
      when "redis"
        RedisStorage.new
      else
        raise ArgumentError, "Unknown storage type: #{storage_type}"
      end
    end
  end
end
