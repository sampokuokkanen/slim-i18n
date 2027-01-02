# frozen_string_literal: true

require 'i18n/backend/base'

module I18n
  module Backend
    # A simple backend that reads translations from YAML files and stores them in
    # an in-memory hash. Relies on the Base backend.
    #
    # The implementation is provided by a Implementation module allowing to easily
    # extend Simple backend's behavior by including modules. E.g.:
    #
    #     module I18n::Backend::Pluralization
    #       def pluralize(*args)
    #         # extended pluralization logic
    #         super
    #       end
    #     end
    #     
    #     I18n::Backend::Simple.include(I18n::Backend::Pluralization)
    class Simple
      module Implementation
        include Base

        # What a backend holds (Held). translations is frozen, as is the Hash of each locale; quick is nil
        # until a text is asked for, and belongs to a version.
        Contents = Data.define(:translations, :initialized, :eager_loaded, :quick, :version) do
          def outdated = with(quick: nil, version: version + 1)
        end
        EMPTY = Contents.new(translations: Hash.new(EMPTY_HASH).freeze, initialized: false, eager_loaded: false, quick: nil, version: 0)
        private_constant :Contents, :EMPTY

        def initialized? = contents.initialized

        # Stores translations for the given locale in memory.
        # This uses a deep merge for the translations hash, so existing
        # translations will be overwritten by new ones only at the deepest
        # level of the hash.
        def store_translations(locale, data, options = EMPTY_HASH)
          if I18n.enforce_available_locales &&
            I18n.available_locales_initialized? &&
            !I18n.locale_available?(locale)
            return data
          end
          locale = locale.to_sym
          data = Utils.deep_symbolize_keys(data) unless options.fetch(:skip_symbolize_keys, false)
          # (a YAML or JSON file's data is frozen throughout)
          data = Utils.deep_freeze_texts(data) unless data.frozen?
          if (gathered = loading)
            self.loading = merged(gathered, locale => data)
          else
            hold(locale => data)
          end
          translations[locale]
        end

        # The files' translations are gathered, and held once: other threads see all of them or none
        def load_translations(*)
          return super if loading

          begin
            self.loading = EMPTY.translations
            super
          ensure
            gathered = loading
            self.loading = nil
            hold(gathered) unless gathered.empty?
          end
        end

        # Get available locales from the translations hash
        def available_locales
          init_translations unless initialized?
          translations.inject([]) do |locales, (locale, data)|
            locales << locale unless data.size <= 1 && (data.empty? || data.has_key?(:i18n))
            locales
          end
        end

        # Clean up translations hash and set initialized to false on reload!
        def reload!
          Held.change(held) { |contents| EMPTY.with(eager_loaded: contents.eager_loaded, version: contents.version + 1) }
          super
        end

        def eager_load!
          init_translations unless initialized?
          Held.change(held) { |contents| contents.with(eager_loaded: true) }
        end

        def translations(do_init: false)
          # To avoid returning empty translations,
          # call `init_translations`
          init_translations if do_init && !initialized?

          gathered = loading
          gathered ? merged(contents.translations, gathered) : contents.translations
        end

        # Another value whenever a translation or a setting has changed, nil before the translations
        # are loaded: for what's worked out from them elsewhere (a number's format)
        def translations_version
          contents = self.contents
          [held, contents.version] if contents.initialized
        end

        # The number of its contents
        def held # :nodoc:
          @held ||= Held.with(self, Held.add(EMPTY))
        end

      protected

        def contents = Held[held]

        def eager_loaded? = contents.eager_loaded

        # What this fiber has gathered of the files it's loading, nil when it isn't
        def loading = Thread.current[:i18n_loading]&.[](held)

        def loading=(gathered)
          Thread.current[:i18n_loading] = (Thread.current[:i18n_loading] || EMPTY_HASH).merge(held => gathered).compact
        end

        def hold(stored)
          Held.change(held) { |contents| contents.with(translations: merged(contents.translations, stored)).outdated }
        end

        def merged(translations, stored)
          stored.reduce(translations) do |all, (locale, data)|
            all.merge(locale => Utils.deep_merge(all[locale], data).freeze).freeze
          end
        end

        def init_translations
          load_translations
          Held.change(held) { |contents| contents.with(initialized: true) }
        end

        # Looks up a translation from the translations hash. Returns nil if
        # either key is nil, or locale, scope or key do not exist as a key in the
        # nested translations hash. Splits keys or scopes containing dots
        # into multiple keys, i.e. <tt>currency.format</tt> is regarded the same as
        # <tt>%w(currency format)</tt>.
        def lookup(locale, key, scope = [], options = EMPTY_HASH)
          init_translations unless initialized?
          keys = I18n.normalize_keys(locale, key, scope, options[:separator])

          keys.inject(translations) do |result, _key|
            return nil unless result.is_a?(Hash)
            unless result.has_key?(_key)
              _key = _key.to_s.to_sym
              return nil unless result.has_key?(_key)
            end
            result = result[_key]
            result = resolve_entry(locale, _key, result, Utils.except(options.merge(:scope => nil), :count)) if result.is_a?(Symbol)
            result
          end
        end
      end

      include Implementation

      class << self
        # (the number is there before anybody has a copy of the object)
        def new(...)
          backend = super
          backend.held
          backend
        end

        # (what's included can change how a translation is found)
        def include(*) = super.tap { Held.outdated! }
        def prepend(*) = super.tap { Held.outdated! }

        private def method_added(*)
          super
          Held.outdated!
        end
      end

      def initialize_copy(other)
        super
        # (CRuby copies the finalizer: the other's contents would go with this one)
        ObjectSpace.undefine_finalizer(self) if ObjectSpace.respond_to?(:undefine_finalizer)
        @held = Held.with(self, Held.add(Held[other.held].outdated))
      end

      # Texts that need no more than their placeholders filled in come from Quick; everything else,
      # and every error, from the methods above.
      def translate(locale, key, options = EMPTY_HASH)
        quick.translate(self, locale, key, options) || super
      end

      # The same for I18n.translate, unless another translate comes before the one above
      def quick_translate(locale, key, options) # :nodoc:
        quick = self.quick
        quick.translate(self, locale, key, options) if quick.first
      end

      def quick # :nodoc:
        Held[held].quick || new_quick
      end

      # The texts of a locale that hasn't been asked for before
      def quick_texts(locale) # :nodoc:
        locale = locale.to_sym
        contents = Held[held]
        kept = contents.quick&.locales&.fetch(locale, nil)
        return kept if kept
        return Quick::NO_TEXTS unless contents.translations.key?(locale)

        texts = Quick.texts(contents.translations[locale])
        Held.change(held) do |now|
          # (unless they've changed in the meantime)
          next now unless now.quick && now.version == contents.version

          now.with(quick: now.quick.with(locales: now.quick.locales.merge(locale => texts).freeze))
        end
        texts
      end

      def extend(*) = super.tap { Held.outdated! }

      private

      def singleton_method_added(*)
        super
        Held.outdated!
      end

      def new_quick
        init_translations unless initialized?
        version = contents.version
        quick = Quick.for(self)
        Held.change(held) { |contents| contents.version == version ? contents.with(quick: quick) : contents }
        quick
      end
    end
  end
end
