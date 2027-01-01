# frozen_string_literal: true

# Optional: require "i18n/rails" in config/application.rb. The t of Rails' views then asks I18n.text first
# when there's only a key, and makes no options on the way to I18n.translate.

require 'i18n'
require 'active_support/lazy_load_hooks'

module I18n
  # In front of ActionView::Helpers::TranslationHelper. What it isn't sure of goes to Rails' own method.
  module ViewTexts
    # (Rails' own pattern: its method is private in 7.0)
    HTML = /(?:_|\b)html\z/
    private_constant :HTML

    def translate(key, **options, &block)
      if options.empty? && !block && (String === key || Symbol === key)
        key = scope_key_by_partial(key)
        text = I18n.text(key)
        return HTML.match?(key) ? text.html_safe : text if text
      end
      super
    end
    alias t translate
  end
end

ActiveSupport.on_load(:action_view) { ActionView::Helpers::TranslationHelper.prepend(I18n::ViewTexts) }
