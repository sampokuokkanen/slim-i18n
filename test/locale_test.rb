require 'test_helper'

class I18nLocaleTest < I18n::TestCase
  # Rails puts such a configuration in place while it renders
  class Proxy < I18n::Config
    attr_reader :original_config

    def initialize(original) = @original_config = original
    def locale = original_config.locale
    def locale=(value)
      original_config.locale = value
    end
  end

  test "a thread starts with the locale of the one that made it, and keeps its own" do
    I18n.locale = :de
    seen = Thread.new { [I18n.locale, (I18n.locale = :fr), I18n.locale] }.value
    assert_equal [:de, :fr, :fr], seen
    assert_equal :de, I18n.locale
  end

  # https://github.com/ruby-i18n/i18n/pull/767
  test "through a configuration that leads to another, too" do
    I18n.config = nil
    I18n.locale = :de
    I18n.config = Proxy.new(I18n.config)
    assert_equal :fr, Thread.new { I18n.locale = :fr; I18n.locale }.value
    assert_equal :de, I18n.locale
  ensure
    I18n.config = nil
  end

  test "a configuration set by hand isn't changed for others" do
    mine = I18n::Config.new
    mine.locale = :de
    I18n.config = mine
    Thread.new { I18n.locale = :fr }.join
    assert_equal :de, I18n.locale
    I18n.with_locale(:es) { assert_equal :es, I18n.locale }
    assert_same mine, I18n.config
  ensure
    I18n.config = nil
  end

  # https://github.com/ruby-i18n/i18n/pull/753
  test "with_locale leaves no locale behind where none was set" do
    I18n.with_locale(:de) { }
    I18n.default_locale = :fr
    assert_equal :fr, I18n.locale
  end

  test "false turns translations off, and with_locale gives it back" do
    I18n.locale = false
    I18n.with_locale(:de) { assert_equal :de, I18n.locale }
    assert_equal false, I18n.locale
    assert_raises(I18n::Disabled) { I18n.t(:a) }
  end
end
