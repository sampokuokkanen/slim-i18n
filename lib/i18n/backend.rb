# frozen_string_literal: true

module I18n
  module Backend
    autoload :Base,           'i18n/backend/base'
    autoload :Chain,          'i18n/backend/chain'
    autoload :Fallbacks,      'i18n/backend/fallbacks'
    autoload :Pluralization,  'i18n/backend/pluralization'
    autoload :Quick,          'i18n/backend/quick'
    autoload :Simple,         'i18n/backend/simple'
    autoload :Transliterator, 'i18n/backend/transliterator'

    NOT_INCLUDED = %i[Cache CacheFile Cascade Flatten Gettext InterpolationCompiler KeyValue LazyLoadable Memoize Metadata].freeze

    def self.const_missing(name)
      return super unless NOT_INCLUDED.include?(name)

      raise NameError.new("I18n::Backend::#{name} isn't part of slim-i18n: use the i18n gem if you need it", name, receiver: self)
    end
  end
end
