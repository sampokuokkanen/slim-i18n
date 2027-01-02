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
        # (super takes the key as it was given: it puts the scope in front itself)
        whole = scope_key_by_partial(key)
        text = I18n.text(whole)
        return HTML.match?(whole) ? text.html_safe : text if text
      end
      super
    end
    alias t translate

    # An app or a gem may have changed the helper's own methods. They would be behind this one, and not be asked.
    def self.put_before(helper)
      rails_own = %i[translate t].all? do |name|
        helper.instance_method(name).source_location&.first&.end_with?("action_view/helpers/translation_helper.rb")
      end
      helper.prepend(self) if rails_own
    end
  end
end

ActiveSupport.on_load(:action_view) { I18n::ViewTexts.put_before(ActionView::Helpers::TranslationHelper) }
