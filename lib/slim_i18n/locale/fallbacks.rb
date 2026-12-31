# Locale Fallbacks
#
# Extends the I18n module to hold a fallbacks instance which is set to an
# instance of I18n::Locale::Fallbacks by default but can be swapped with a
# different implementation.
#
# Locale fallbacks will compute a number of fallback locales for a given locale.
# For example:
#
# <pre><code>
# I18n.fallbacks[:"es-MX"] # => [:"es-MX", :es, :en] </code></pre>
#
# Locale fallbacks always fall back to
#
#   * all parent locales of a given locale (e.g. :es for :"es-MX") first,
#   * the current default locales and all of their parents second
#
# The default locales are set to [] by default but can be set to something else.
#
# One can additionally add any number of additional fallback locales manually.
# These will be added before the default locales to the fallback chain. For
# example:
#
#   # using a custom locale as default fallback locale
#
#   I18n.fallbacks = I18n::Locale::Fallbacks.new(:"en-GB", :"de-AT" => :de, :"de-CH" => :de)
#   I18n.fallbacks[:"de-AT"] # => [:"de-AT", :de, :"en-GB", :en]
#   I18n.fallbacks[:"de-CH"] # => [:"de-CH", :de, :"en-GB", :en]
#
#   # mapping fallbacks to an existing instance
#
#   # people speaking Catalan also speak Spanish as spoken in Spain
#   fallbacks = I18n.fallbacks
#   fallbacks.map(:ca => :"es-ES")
#   fallbacks[:ca] # => [:ca, :"es-ES", :es, :"en-US", :en]
#
#   # people speaking Arabian as spoken in Palestine also speak Hebrew as spoken in Israel
#   fallbacks.map(:"ar-PS" => :"he-IL")
#   fallbacks[:"ar-PS"] # => [:"ar-PS", :ar, :"he-IL", :he, :"en-US", :en]
#   fallbacks[:"ar-EG"] # => [:"ar-EG", :ar, :"en-US", :en]
#
#   # people speaking Sami as spoken in Finland also speak Swedish and Finnish as spoken in Finland
#   fallbacks.map(:sms => [:"se-FI", :"fi-FI"])
#   fallbacks[:sms] # => [:sms, :"se-FI", :se, :"fi-FI", :fi, :"en-US", :en]

module I18n
  module Locale
    class Fallbacks < Hash
      # What they hold (Held): the mappings, the defaults, and the locales worked out, by locale
      Rules = Data.define(:mappings, :defaults, :found) do
        def outdated = self
      end
      private_constant :Rules

      def initialize(*mappings)
        @held = Held.with(self, Held.add(Rules.new(mappings: {}.freeze, defaults: [].freeze, found: {}.freeze)))
        map(mappings.pop) if mappings.last.is_a?(Hash)
        self.defaults = mappings.empty? ? [] : mappings
      end

      def initialize_copy(other)
        super
        @held = Held.with(self, Held.add(other.rules))
      end

      def defaults=(defaults)
        defaults = defaults.flat_map { |default| compute(default, false) }.freeze
        Held.change(@held) { |rules| rules.with(defaults: defaults) }
      end

      def defaults = rules.defaults

      def [](locale)
        raise InvalidLocale.new(locale) if locale.nil?
        raise Disabled.new('fallback#[]') if locale == false
        locale = locale.to_sym
        rules.found[locale] || store(locale, compute(locale).freeze)
      end

      def store(locale, locales)
        Held.change(@held) { |rules| rules.with(found: rules.found.merge(locale => locales).freeze) }
        locales
      end
      alias_method :[]=, :store

      def clear
        Held.change(@held) { |rules| rules.with(found: {}.freeze) }
        self
      end

      def to_h = rules.found
      def keys = to_h.keys
      def key?(locale) = to_h.key?(locale)
      def size = to_h.size
      def each(&) = to_h.each(&)

      def map(*args, &block)
        if args.count == 1 && !block_given?
          added = args.first.to_h { |from, to| [from.to_sym, Array(to).map(&:to_sym)] }
          Held.change(@held) do |rules|
            rules.with(mappings: rules.mappings.merge(added) { |_, old, new| old + new }.freeze)
          end
          args.first
        else
          rules.mappings.map(*args, &block)
        end
      end

      def empty?
        rules.mappings.empty? && defaults.empty?
      end

      def inspect
       "#<#{self.class.name} @map=#{rules.mappings.inspect} @defaults=#{defaults.inspect}>"
      end

      protected

      def rules = Held[@held]

      def compute(tags, include_defaults = true, exclude = [])
        result = []
        Array(tags).each do |tag|
          parsed_tag = I18n::Locale::Tag.tag(tag)
          # The current Tag implementation (e.g. Rfc4646) may fail to parse
          # the given tag and return nil - fall back to just the tag itself,
          # with no parents, rather than raising.
          tags = (parsed_tag ? parsed_tag.self_and_parents.map! { |t| t.to_sym } : [tag.to_sym]) - exclude
          result += tags
          mappings = rules.mappings
          tags.each { |_tag| result += compute(mappings[_tag], false, exclude + result) if mappings[_tag] }
        end

        result.push(*defaults) if include_defaults
        result.uniq!
        result.compact!
        result
      end
    end
  end
end
