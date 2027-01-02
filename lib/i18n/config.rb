# frozen_string_literal: true

require 'set'

module I18n
  class Config
    # There from the start, and read with ||. For ||= Ruby checks each time that the variable exists, and
    # these are read for every text.
    @@backend = @@default_locale = @@available_locales_set = nil

    # The only configuration value that is not global and scoped to thread is :locale.
    # It defaults to the default_locale.
    def locale
      # (false is a locale too: translations are off)
      locale = kept_locale
      locale.nil? ? default_locale : locale
    end

    # Where the locale is, nil if none was set: Shared has another place for it. Everything else goes
    # through locale and locale=, which others redefine here (gettext_i18n_rails does).
    def kept_locale # :nodoc:
      @locale if defined?(@locale)
    end

    def kept_locale=(locale) # :nodoc:
      @locale = locale
    end

    def with(**attrs)
      dup.tap do |copy|
        attrs.each do |name, value|
          copy.public_send("#{name}=", value)
        end
      end
    end

    # Sets this configuration as the current one for the active execution context.
    # The stored configuration is frozen to avoid sharing mutable state between fibers.
    def set!
      freeze
      I18n.config = self
      self
    end

    # Sets the locale of this configuration.
    def locale=(locale)
      I18n.enforce_available_locales!(locale)
      self.kept_locale = locale && locale.to_sym
    end

    # Returns the current backend. Defaults to +Backend::Simple+.
    def backend
      @@backend || (@@backend = Backend::Simple.new)
    end

    # Sets the current backend. Used to set a custom backend.
    def backend=(backend)
      @@backend = backend
    end

    # Returns the current default locale. Defaults to :'en'
    def default_locale
      @@default_locale || (@@default_locale = :en)
    end

    # Sets the current default locale. Used to set a custom default locale.
    def default_locale=(locale)
      I18n.enforce_available_locales!(locale)
      @@default_locale = locale && locale.to_sym
    end

    # Returns an array of locales for which translations are available.
    # Unless you explicitly set these through I18n.available_locales=
    # the call will be delegated to the backend.
    def available_locales
      @@available_locales ||= nil
      @@available_locales || backend.available_locales
    end

    # Caches the available locales list as both strings and symbols in a Set, so
    # that we can have faster lookups to do the available locales enforce check.
    def available_locales_set #:nodoc:
      @@available_locales_set || (@@available_locales_set = available_locales.each_with_object(Set.new) do |locale, set|
        set << locale.to_s << locale.to_sym
      end)
    end

    # Sets the available locales.
    def available_locales=(locales)
      @@available_locales = Array(locales).map { |locale| locale.to_sym }
      @@available_locales = nil if @@available_locales.empty?
      @@available_locales_set = nil
    end

    # Returns true if the available_locales have been initialized
    def available_locales_initialized?
      ( !!defined?(@@available_locales) && !!@@available_locales )
    end

    # Clears the available locales set so it can be recomputed again after I18n
    # gets reloaded.
    def clear_available_locales_set #:nodoc:
      @@available_locales_set = nil
    end

    # Returns the current default scope separator. Defaults to '.'
    def default_separator
      @@default_separator ||= '.'
    end

    # Sets the current default scope separator.
    def default_separator=(separator)
      Held.outdated!
      @@default_separator = separator
    end

    # Returns the current exception handler. Defaults to an instance of
    # I18n::ExceptionHandler.
    def exception_handler
      @@exception_handler ||= ExceptionHandler.new
    end

    # Sets the exception handler.
    def exception_handler=(exception_handler)
      @@exception_handler = exception_handler
    end

    # Returns the current handler for situations when interpolation argument
    # is missing. MissingInterpolationArgument will be raised by default.
    def missing_interpolation_argument_handler
      @@missing_interpolation_argument_handler ||= lambda do |missing_key, provided_hash, string|
        raise MissingInterpolationArgument.new(missing_key, provided_hash, string)
      end
    end

    # Sets the missing interpolation argument handler. It can be any
    # object that responds to #call. The arguments that will be passed to #call
    # are the same as for MissingInterpolationArgument initializer. Use +Proc.new+
    # if you don't care about arity.
    #
    # == Example:
    # You can suppress raising an exception and return string instead:
    #
    #   I18n.config.missing_interpolation_argument_handler = Proc.new do |key|
    #     "#{key} is missing"
    #   end
    def missing_interpolation_argument_handler=(exception_handler)
      @@missing_interpolation_argument_handler = exception_handler
    end

    # Allow clients to register paths providing translation data sources. The
    # backend defines acceptable sources.
    #
    # E.g. the provided SimpleBackend accepts a list of paths to translation
    # files which are either named *.rb and contain plain Ruby Hashes or are
    # named *.yml and contain YAML data. So for the SimpleBackend clients may
    # register translation files like this:
    #   I18n.load_path << 'path/to/locale/en.yml'
    def load_path
      @@load_path ||= []
    end

    # Sets the load path instance. Custom implementations are expected to
    # behave like a Ruby Array.
    def load_path=(load_path)
      @@load_path = load_path
      @@available_locales_set = nil
      backend.reload!
    end

    # Whether or not to verify if locales are in the list of available locales.
    # Defaults to true.
    @@enforce_available_locales = true
    def enforce_available_locales
      @@enforce_available_locales
    end

    def enforce_available_locales=(enforce_available_locales)
      @@enforce_available_locales = enforce_available_locales
    end

    # Returns the current interpolation patterns. Defaults to
    # I18n::DEFAULT_INTERPOLATION_PATTERNS.
    @@interpolation_patterns = nil

    # nil while they're the usual ones, and nobody has asked for the Array
    def interpolation_patterns_in_use # :nodoc:
      @@interpolation_patterns
    end

    def interpolation_patterns
      @@interpolation_patterns ||= begin
        Held.outdated!
        I18n::DEFAULT_INTERPOLATION_PATTERNS.dup
      end
    end

    # Sets the current interpolation patterns. Used to set a interpolation
    # patterns.
    #
    # E.g. using {{}} as a placeholder like "{{hello}}, world!":
    #
    #   I18n.config.interpolation_patterns << /\{\{(\w+)\}\}/
    def interpolation_patterns=(interpolation_patterns)
      Held.outdated!
      @@interpolation_patterns = interpolation_patterns
    end

    # The configuration of every fiber that hasn't set another. It holds nothing itself: the locale
    # is a Symbol in the fiber's storage, so nobody can change another's.
    class Shared < Config
      def kept_locale = Fiber[:i18n_locale] # :nodoc:

      # (nil: as if none had been set)
      def kept_locale=(locale) # :nodoc:
        Fiber[:i18n_locale] = locale
        I18n.locale_changed
      end

      # A copy is a configuration of its own
      def dup
        Config.new.tap { |copy| copy.kept_locale = kept_locale }
      end
    end

    SHARED = Shared.new

    @own_locale = true

    class << self
      # Whether locale and locale= are those written here. If not, only they know where the locale is.
      def own_locale? = @own_locale # :nodoc:

      def prepend(*) = super.tap { @own_locale = false }

      private

      def method_added(name)
        super
        @own_locale = false if name == :locale || name == :locale=
      end
    end
  end
end
