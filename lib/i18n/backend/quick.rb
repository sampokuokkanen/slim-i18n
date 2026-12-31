# frozen_string_literal: true

module I18n
  module Backend
    # The texts of a Simple backend, split at their placeholders the first time they're asked for.
    #
    # It answers only what it's sure of: a String, or a Hash of plural forms, that's found under
    # its key, with a value for each placeholder. For the rest it returns nil, and the general
    # code runs. A store, like anything else that can change a text, makes every Quick outdated.
    class Quick
      # A text without placeholders has no parts. A part is a String or a placeholder's Symbol.
      Text = Struct.new(:text, :parts)
      # The Hash of plural forms, and the Text of each
      Plural = Struct.new(:entry, :forms)
      # An Array (names of days, …), given as it is when there's nothing to fill in
      List = Struct.new(:entries)

      # Options that the general code handles
      OTHERS = %i[separator skip_interpolation fallback_in_progress fallback_original_locale].to_h { |k| [k, true] }.freeze
      SCOPES = 0
      private_constant :SCOPES

      PLACEHOLDER = /%\{([\w|]+)\}/
      # What only the general code writes: %% and %<name>.2f
      OTHER_PLACEHOLDER = /%%|%<\w+>/

      # Never answers
      class None
        def initialize(generation)
          @generation = generation
        end

        def current? = @generation == Quick.generation

        def first = false
        def translate(_locale, _key, _options) = nil
      end

      @generation = 0

      class << self
        attr_reader :generation

        # Something that the kept texts depend on has changed: the translations of a backend, its
        # methods, a setting
        def outdated!
          @generation += 1
        end

        # (the number is read before the translations: what's stored in between makes this one outdated)
        def for(backend)
          generation = self.generation
          own_methods?(backend) ? new(backend, backend.translations, generation) : None.new(generation)
        end

        # (naming it would load it, and I18n.fallbacks with it)
        def fallbacks?(backend) = !Backend.autoload?(:Fallbacks) && backend.is_a?(Fallbacks)

        private

        DECIDING = %i[lookup resolve resolve_entry default interpolate translations on_fallback].freeze
        private_constant :DECIDING

        # Whether each method that decides about a text is the one written here. (A translate of a
        # subclass, or in front of Simple's, comes before this one: it calls it or it doesn't.)
        def own_methods?(backend)
          own = [Simple::Implementation, Base]
          own << Fallbacks if fallbacks?(backend)
          # (RuBEAM's objects have no class of their own)
          classes = (RUBY_ENGINE == "rubeam" ? backend.class : backend.singleton_class).ancestors
          behind = classes.drop(classes.index(Simple) + 1)

          (behind - own).none? { |c| defines?(c, :translate) } &&
            (classes - own).none? { |c| DECIDING.any? { |name| defines?(c, name) } }
        end

        def defines?(mod, name) = mod.method_defined?(name, false) || mod.private_method_defined?(name, false)
      end

      def initialize(backend, translations, generation)
        @backend = backend
        @translations = translations
        @generation = generation
        @first = backend.method(:translate).owner == Simple
        @fallbacks = Quick.fallbacks?(backend)
        # (once somebody has had the Array of patterns, it can change at any time)
        @patterns = I18n.config.interpolation_patterns_in_use
        @own_plural = backend.method(:pluralize).owner == Base
        # (those with a scope beside the others, by it: no key is an Integer)
        @entries = translations.to_h { |locale, _| [locale, Kept.new.tap { |kept| kept[SCOPES] = Kept.new }] }.freeze
      end

      # Whether the backend's first translate is Simple's
      attr_reader :first

      def current? = @generation == Quick.generation

      def translate(locale, key, options)
        return unless (Symbol === key || String === key) && !key.empty?
        return if @patterns && @patterns != DEFAULT_INTERPOLATION_PATTERNS

        if options.empty?
          scope = default = nil
        else
          return if options.any? { |name, _| OTHERS.key?(name) }

          scope = options[:scope]
          default = options[:default]
        end
        found = entry(locale, key, scope)

        if found.nil?
          return if default.nil? && (!@fallbacks || options.key?(:default))

          locale, found = elsewhere(locale, key, scope, default, options)
        end

        case found
        when Text
          parts = found.parts
          parts ? fill(parts, options) : +found.text
        when Plural
          return unless (count = options[:count]) && (found = plural(locale, found, count))

          parts = found.parts
          parts ? fill(parts, options) : +found.text
        when List
          found.entries if options.all? { |name, _| RESERVED_KEYS.include?(name) }
        end
      end

      private

      # In the locales to fall back to, the key and then the Symbols among the defaults in each; then
      # the default that's a String
      def elsewhere(locale, key, scope, default, options)
        locales = @fallbacks && options.fetch(:fallback, true) ? I18n.fallbacks[locale] : [locale]
        defaults = Array === default ? default : [default]
        symbols = defaults.take_while { |item| Symbol === item }

        locales.each do |other|
          found = entry(other, key, scope)
          return other, found unless found.nil?

          symbols.each do |symbol|
            found = entry(other, symbol, scope)
            return other, found unless found.nil?
          end
        end

        text = defaults[symbols.size]
        [locale, Text.new(text, nil)] if text.instance_of?(String) && !text.include?('%')
      end

      # The Text, Plural or List of a key, false for another kind of value, nil if there's none
      def entry(locale, key, scope)
        kept = @entries[locale]
        if kept.nil?
          return unless String === locale && @entries.key?(locale.to_sym)

          kept = @entries[locale = locale.to_sym]
        end
        if scope
          scoped = kept[SCOPES][scope]
          kept[SCOPES][Array === scope ? scope.dup.freeze : scope] = scoped = Kept.new if scoped.nil?
          kept = scoped
        end

        found = kept[key]
        if found.nil?
          found = read(locale, key, scope)
          kept[key] = found.nil? ? :none : found
        end
        found == :none ? nil : found
      end

      def read(locale, key, scope)
        keys = I18n.normalize_keys(locale, key, scope)
        return false if keys.size < 2

        value = keys.inject(@translations) do |hash, name|
          # (a link on the way is for the general code)
          return hash.nil? ? nil : false unless Hash === hash

          hash.fetch(name) { hash[name.to_s.to_sym] }
        end

        case value
        when nil then nil
        when String then text(value) || false
        when Hash then plural_forms(value) || false
        when Array then List.new(value).freeze
        else false
        end
      end

      def text(string)
        return unless string.instance_of?(String) && !string.match?(OTHER_PLACEHOLDER) && !string.match?(I18n.reserved_keys_pattern)

        parts = string.split(PLACEHOLDER, -1)
        parts = parts.each_with_index.filter_map { |part, i| i.odd? ? part.to_sym : (-part unless part.empty?) }.freeze
        Text.new(-string, (parts if parts.any?(Symbol))).freeze
      rescue ::ArgumentError
        nil # (bytes that aren't valid in its encoding)
      end

      def plural_forms(hash)
        forms = {}.compare_by_identity
        hash.each_value do |value|
          form = text(value) if String === value
          forms[value] = form if form
        end
        Plural.new(hash, forms.freeze).freeze unless forms.empty?
      end

      def plural(locale, plural, count)
        entry = plural.entry
        form = if @own_plural
          entry[count == 0 && entry.key?(:zero) ? :zero : (count == 1 ? :one : :other)]
        else
          @backend.send(:pluralize, locale, entry, count)
        end
        plural.forms[form]
      end

      def fill(parts, options)
        filled = +''
        parts.each do |part|
          if Symbol === part
            value = options[part]
            # (no value: an error; one that can be called is called with all of them)
            return if value.nil? || value.respond_to?(:call)

            filled << value.to_s
          else
            filled << part
          end
        end
        filled
      end
    end
  end
end
