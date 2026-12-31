# frozen_string_literal: true

module I18n
  # Values worked out once and read by every thread. A reader takes them from a frozen Hash
  # without a lock. New ones wait beside it, under a lock, and are published together once the
  # waiting ones have been read as often as there are values to copy, so copying stays cheap.
  class Kept
    # keys can come from what users type: past this many, a new value isn't kept
    LIMIT = 50_000

    if RUBY_ENGINE == "rubeam"
      # (its objects are values, so the values are in a table that every process shares)
      require "concurrent/map"

      def initialize
        @table = Concurrent::Map.new
      end

      def [](key) = @table[key]

      def []=(key, value)
        @table[key] = value if @table.size < LIMIT
      end

      def size = @table.size
    else
      def initialize
        @lock = Mutex.new
        @published = {}.freeze
        @waiting = {}
        @reads = 0
      end

      def [](key)
        value = @published[key]
        value.nil? ? waiting(key) : value
      end

      def []=(key, value)
        @lock.synchronize { @waiting[key] = value if size < LIMIT }
      end

      def size = @published.size + @waiting.size

      private

      def waiting(key)
        @lock.synchronize do
          value = @waiting[key]
          value = @published[key] if value.nil?
          next value if value.nil? || (@reads += 1) <= size

          @published = @published.merge(@waiting).freeze
          @waiting = {}
          @reads = 0
          value
        end
      end
    end
  end
end
