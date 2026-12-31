# frozen_string_literal: true

module I18n
  module Backend
    # The texts of a Simple backend, split at their placeholders the first time they're asked for.
    #
    # It answers only what it's sure of: a String, or a Hash of plural forms, that's found under
    # its key, with a value for each placeholder. For the rest it returns nil, and the general
    # code runs. It holds for one table of translations: a store makes another table, and with it
    # another Quick.
    class Quick
      # A text without placeholders has no parts. A part is a String or a placeholder's Symbol.
      Text = Struct.new(:text, :parts)
      # The Hash of plural forms, and the Text of each
      Plural = Struct.new(:entry, :forms)

      # Options that the general code handles
      OTHERS = %i[separator skip_interpolation fallback_in_progress fallback_original_locale].to_h { |k| [k, true] }.freeze
      PLACEHOLDER = /%\{([\w|]+)\}/
      # What only the general code writes: %% and %<name>.2f
      OTHER_PLACEHOLDER = /%%|%<\w+>/

      # Never answers
      class None
        def initialize(translations, generation)
          @translations = translations
          @generation = generation
        end

        def current?(translations)
          @translations.equal?(translations) && @generation == Quick.generation
        end

        def translate(_locale, _key, _options) = nil
      end

      @generation = 0

      class << self
        attr_reader :generation

        # Something that the kept texts depend on has changed
        def outdated!
          @generation += 1
        end

        def for(backend, translations)
          own_methods?(backend) ? new(backend, translations, generation) : None.new(translations, generation)
        end

        # (naming it would load it, and I18n.fallbacks with it)
        def fallbacks?(backend) = !Backend.autoload?(:Fallbacks) && backend.is_a?(Fallbacks)

        private

        # Whether each method that decides about a text is the one written here. (A translate of a
        # subclass, or in front of Simple's, comes before this one: it calls it or it doesn't.)
        def own_methods?(backend)
          own = [Simple::Implementation, Base]
          own << Fallbacks if fallbacks?(backend)

          %i[translate lookup resolve resolve_entry default interpolate translations on_fallback].all? do |name|
            method = backend.method(name) if backend.respond_to?(name, true)
            if name == :translate
              method = method.super_method until method.owner == Simple
              method = method.super_method
            end
            method = method.super_method while method && own.include?(method.owner)
            method.nil?
          end
        end
      end

      def initialize(backend, translations, generation)
        @backend = backend
        @translations = translations
        @generation = generation
        @fallbacks = Quick.fallbacks?(backend)
        @own_plural = backend.method(:pluralize).owner == Base
        @entries = translations.to_h { |locale, _| [locale, Kept.new] }.freeze
      end

      def current?(translations)
        @translations.equal?(translations) && @generation == Quick.generation
      end

      def translate(locale, key, options)
        return unless Symbol === key || String === key
        return unless I18n.config.usual_interpolation_patterns?

        if options.empty?
          found = entry(locale, key)
        else
          return if options.any? { |name, _| OTHERS.key?(name) }

          scope = options[:scope]
          found = entry(locale, scope ? [scope, key] : key)
        end

        if found.nil? && @fallbacks && !options[:default] && options.fetch(:fallback, true)
          fallbacks = I18n.fallbacks[locale]
          index = 0
          while found.nil? && index < fallbacks.size
            locale = fallbacks[index]
            found = entry(locale, scope ? [scope, key] : key)
            index += 1
          end
        end
        return unless found

        if Plural === found
          return unless (count = options[:count])

          found = plural(locale, found, count)
          return unless found
        end

        parts = found.parts
        parts ? fill(parts, options) : +found.text
      end

      private

      # The Text or Plural of a key, false for another kind of value, nil if there's none
      def entry(locale, key)
        kept = @entries[locale]
        return (@entries.key?(locale.to_sym) ? entry(locale.to_sym, key) : nil) if kept.nil? && String === locale
        return unless kept

        found = kept[key]
        if found.nil?
          found = read(locale, key)
          key = [Array === key[0] ? key[0].dup.freeze : key[0], key[1]].freeze if Array === key
          kept[key] = found.nil? ? :none : found
        end
        found == :none ? nil : found
      end

      def read(locale, key)
        scope, key = key if Array === key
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
