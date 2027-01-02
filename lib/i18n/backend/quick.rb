# frozen_string_literal: true

module I18n
  module Backend
    # The texts of a Simple backend by their whole key ("shop.title"), split at their placeholders: a
    # frozen Hash for each locale, made when the locale is first used.
    #
    # It answers only what it's sure of: a String, or a Hash of plural forms, that's found under
    # its key, with a value for each placeholder, or else a default that's a String or an Integer.
    # For the rest it returns nil, and the general code runs. A store, or anything else that can
    # change a text, throws it away.
    class Quick < Data.define(:usable, :first, :fallbacks, :own_plural, :patterns, :locales)
      # In a locale's Hash: a text without placeholders is a String, and one with them an Array of its
      # Strings and the placeholders' Symbols. false is for the general code. So is each key that
      # isn't there, in a locale that's ODD (it has links, which lead anywhere).
      # The Hash of plural forms, and the text of each
      Plural = Struct.new(:entry, :forms)
      # An Array (names of days, …), given as it is when there's nothing to fill in
      List = Struct.new(:entries)
      ODD = :odd
      NO_TEXTS = {}.freeze

      # Options that the general code handles
      OTHERS = %i[separator skip_interpolation fallback_in_progress fallback_original_locale].to_h { |k| [k, true] }.freeze

      PLACEHOLDER = /%\{([\w|]+)\}/
      # What only the general code writes: %% and %<name>.2f
      OTHER_PLACEHOLDER = /%%|%<\w+>/

      DECIDING = %i[lookup resolve resolve_entry default interpolate translations on_fallback].freeze
      private_constant :DECIDING

      class << self
        def for(backend)
          new(
            usable: I18n.default_separator == '.' && own_methods?(backend),
            first: backend.method(:translate).owner == Simple,
            fallbacks: fallbacks?(backend),
            own_plural: backend.method(:pluralize).owner == Base,
            # (once somebody has had the Array of patterns, it can change at any time)
            patterns: I18n.config.interpolation_patterns_in_use,
            locales: NO_TEXTS
          )
        end

        # {"shop.title" => its text}
        def texts(translations)
          found = {}
          whole = add(translations, nil, found)
          whole ? found.freeze : { ODD => true }.freeze
        end

        private

        # (naming it would load it, and I18n.fallbacks with it)
        def fallbacks?(backend) = !Backend.autoload?(:Fallbacks) && backend.is_a?(Fallbacks)

        # Whether each method that decides about a text is the one written here. (A translate of a
        # subclass, or in front of Simple's, comes before this one: it calls it or it doesn't.)
        def own_methods?(backend)
          own = [Simple::Implementation, Base]
          own << Fallbacks if fallbacks?(backend)
          classes = backend.class.ancestors
          behind = classes.drop(classes.index(Simple) + 1)

          (behind - own).none? { |c| defines?(c, :translate) } &&
            (classes - own).none? { |c| DECIDING.any? { |name| defines?(c, name) } } &&
            # (those of the object alone)
            DECIDING.all? { |name| !backend.respond_to?(name, true) || own.include?(backend.method(name).owner) }
        end

        def defines?(mod, name) = mod.method_defined?(name, false) || mod.private_method_defined?(name, false)

        # false when two names are the same one here (1 and :"1")
        def add(hash, prefix, found)
          hash.each do |name, value|
            name = name.to_s
            # (the general code splits its keys at each ".", and never finds this)
            next if value.nil? || name.empty? || name.include?('.')

            found[ODD] = true if Symbol === value || name.start_with?('+')
            name = "#{prefix}.#{name}" if prefix
            return false if found.key?(name)

            found[name.freeze] = text(value)
            return false if Hash === value && !add(value, name, found)
          end
          true
        end

        def text(value)
          case value
          when String then split(value)
          when Hash then plural_forms(value)
          when Array then List.new(value).freeze
          else false
          end
        end

        def split(string)
          return false unless string.instance_of?(String) && !string.match?(OTHER_PLACEHOLDER) && !string.match?(I18n.reserved_keys_pattern)

          parts = string.split(PLACEHOLDER, -1)
          return -string if parts.size < 2

          parts.each_with_index.filter_map { |part, i| i.odd? ? part.to_sym : (-part unless part.empty?) }.freeze
        rescue ::ArgumentError
          false # (bytes that aren't valid in its encoding)
        end

        def plural_forms(hash)
          forms = {}
          hash.each do |name, value|
            form = split(value) if String === value
            forms[name] = form if form
          end
          forms.empty? ? false : Plural.new(hash, forms.freeze).freeze
        end
      end

      def outdated = with(locales: NO_TEXTS)

      def translate(backend, locale, key, options)
        return unless usable && locale && (Symbol === key || String === key || (key.nil? && options[:default]))
        return if patterns && patterns != DEFAULT_INTERPOLATION_PATTERNS

        if options.empty?
          scope = default = nil
        else
          return if options.any? { |name, _| OTHERS.key?(name) }

          scope = options[:scope]
          default = options[:default]
        end
        found = entry(backend, locale, key, scope)

        if found.nil?
          return if default.nil? && (!fallbacks || options.key?(:default))

          locale, found = elsewhere(backend, locale, key, scope, default, options)
        end

        if Plural === found
          return unless (count = options[:count])

          found = plural(backend, locale, found, count)
        end

        case found
        when String then found.frozen? ? found : found.dup.freeze # (a default can be the caller's own)
        when Integer then found # (only a default: a number that's stored is for the general code)
        when Array then fill(found, options)
        when List
          found.entries if options.all? { |name, _| RESERVED_KEYS.include?(name) }
        end
      end

      private

      # In the locales to fall back to, the key and then the Symbols among the defaults in each; then
      # the default that's a String, or an Integer (Rails' views give one, to see that a key is missing)
      def elsewhere(backend, locale, key, scope, default, options)
        others = fallbacks && options.fetch(:fallback, true) ? I18n.fallbacks[locale] : [locale]
        defaults = Array === default ? default : [default]
        symbols = defaults.take_while { |item| Symbol === item }

        others.each do |other|
          found = entry(backend, other, key, scope)
          return other, found unless found.nil?

          symbols.each do |symbol|
            found = entry(backend, other, symbol, scope)
            return other, found unless found.nil?
          end
        end

        last = defaults[symbols.size]
        [locale, last] if Integer === last || (last.instance_of?(String) && !last.include?('%'))
      end

      # What's in the locale's Hash, false for the general code, nil if there's nothing
      def entry(backend, locale, key, scope)
        return if key.nil?

        texts = locales[locale] || backend.quick_texts(locale)
        key = key.name if Symbol === key
        case scope
        when nil then nil
        when Symbol, String then key = "#{scope}.#{key}"
        when Array then key = "#{scope.size == 1 ? scope[0] : scope.join('.')}.#{key}" unless scope.empty?
        else return false
        end

        found = texts[key]
        found.nil? && (texts.key?(ODD) || odd?(key)) ? false : found
      end

      # What the general code finds in its own way: "a..b" is a.b, "+1" is 1
      def odd?(key)
        key.empty? || key.start_with?('.', '+') || key.end_with?('.') || key.include?('..') || key.include?('.+')
      end

      def plural(backend, locale, plural, count)
        entry = plural.entry
        name = if own_plural
          count == 0 && entry.key?(:zero) ? :zero : (count == 1 && entry.key?(:one) ? :one : :other)
        else
          entry.key(backend.send(:pluralize, locale, entry, count))
        end
        plural.forms[name]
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
        filled.freeze
      end
    end
  end
end
