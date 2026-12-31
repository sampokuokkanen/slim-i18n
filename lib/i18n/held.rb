# frozen_string_literal: true

module I18n
  # What backends and fallbacks hold. The object has a number, and its contents are here, in a frozen
  # Hash that every change replaces. So a reader needs no lock and never sees half a change, and there
  # is one of them for all threads, also where objects are values that each thread has a copy of (RuBEAM).
  module Held
    # keys can come from what users type: past this many in a table, a new value isn't kept
    LIMIT = 1_000
    LOCK = Mutex.new
    FREED = Queue.new
    private_constant :LOCK, :FREED

    @contents = {}.freeze
    @last = 0
    @kept = {}.freeze

    class << self
      def [](id) = @contents[id]

      # The number of new contents
      def add(contents)
        LOCK.synchronize do
          gone = Array.new(FREED.size) { FREED.pop }
          @last += 1
          @contents = @contents.except(*gone).merge(@last => contents).freeze
          @last
        end
      end

      # The block gets the contents and returns the new ones. (No other method of this module, nor
      # anything that a program can define, may be called in it.)
      def change(id)
        LOCK.synchronize do
          changed = yield(@contents[id])
          @contents = @contents.merge(id => changed).freeze
          changed
        end
      end

      # Something that contents were worked out from has changed: a setting, a class's methods
      def outdated!
        LOCK.synchronize { @contents = @contents.transform_values(&:outdated).freeze }
      end

      # The contents go when their object does
      def with(object, id)
        ObjectSpace.define_finalizer(object, freeing(id)) if ObjectSpace.respond_to?(:define_finalizer)
        id
      end

      # The block's value, worked out once for a key
      def kept(table, key)
        values = @kept[table]
        value = values[key] if values
        value.nil? ? keep(table, key, yield) : value
      end

      private

      def keep(table, key, value)
        LOCK.synchronize do
          values = @kept[table] || {}
          @kept = @kept.merge(table => values.merge(key => value).freeze).freeze if values.size < LIMIT
        end
        value
      end

      # (made here, where the object isn't: it would never go)
      def freeing(id) = proc { FREED << id }
    end
  end
end
