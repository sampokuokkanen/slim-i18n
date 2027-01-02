require 'test_helper'

# gettext_i18n_rails redefines I18n::Config#locale and #locale=, so that gettext has the locale. (In
# processes of their own: the methods stay redefined.)
class I18nRedefinedLocaleTest < I18n::TestCase
  ELSEWHERE = <<~RUBY
    module Elsewhere
      class << self
        attr_writer :locale
        def locale = @locale || :en
      end
    end
  RUBY
  REDEFINED = "class I18n::Config; def locale = Elsewhere.locale; def locale=(locale); Elsewhere.locale = locale; end; end"
  PREPENDED = "I18n::Config.prepend(Module.new { def locale = Elsewhere.locale; def locale=(locale); super; Elsewhere.locale = locale; end })"
  CALLS = <<~RUBY
    both = -> { seen << I18n.locale << Elsewhere.locale }
    I18n.with_locale(:de) { both.(); I18n.with_locale(:fr) { both.() }; both.() }
    both.()
    I18n.locale = :nl
    both.()
    I18n.with_locale(:de) { I18n.config.dup; both.() }
    both.()
    Elsewhere.locale = :fi
    both.()
  RUBY

  { "redefined" => REDEFINED, "prepended" => PREPENDED }.each do |name, change|
    test "a locale and locale= that are #{name} in Config are the ones that are used" do
      code = "require 'i18n'; I18n.enforce_available_locales = false; seen = []\n#{ELSEWHERE}\n#{change}\n#{CALLS}\nprint seen.join(' ')"
      expected = %w[de fr de en nl de nl fi].flat_map { |locale| [locale, locale] }.join(" ")
      assert_equal expected, IO.popen([RbConfig.ruby, "-I#{File.expand_path("../lib", __dir__)}", "-e", code], &:read)
    end
  end
end
