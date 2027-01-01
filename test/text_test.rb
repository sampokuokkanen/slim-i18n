require 'test_helper'

class I18nTextTest < I18n::TestCase
  def setup
    I18n.backend = I18n::Backend::Simple.new
    super
    store_translations(:en, title: "Shops", empty: "", hello: "Hello %{name}", percent: "100%%", list: %w[a b], called: ->(*) { "x" }, number: 1,
                            shop: { title: "Shop" }, things: { one: "a thing", other: "%{count} things" })
    store_translations(:de, title: "Läden")
  end

  test "text: the text under a key, and the same one as translate's" do
    assert_equal ["Shops", "Shops", "Shop", ""], [:title, "title", "shop.title", :empty].map { |key| I18n.text(key) }
    assert_same I18n.t(:title), I18n.text(:title) if RUBY_ENGINE == "ruby"
    assert_predicate I18n.text(:title), :frozen?
  end

  test "text: in the locale that's set or given" do
    assert_equal ["Läden", "Läden"], [I18n.text(:title, :de), I18n.text(:title, "de")]
    assert_equal "Läden", I18n.with_locale(:de) { I18n.text(:title) }
    assert_nil I18n.text("shop.title", :de)
  end

  test "text: nil for all that isn't a text, or needs values" do
    [:hello, :percent, :list, :called, :number, :shop, :things, :missing, "", nil, 1, [:title]].each { |key| assert_nil I18n.text(key), key.inspect }
  end

  test "text: nil, and no error, in a locale that isn't available or when translations are off" do
    assert_nil I18n.with_locale(false) { I18n.text(:title) }
    I18n.available_locales = [:en]
    I18n.enforce_available_locales = true
    assert_equal "Shops", I18n.text(:title)
    assert_nil I18n.text(:title, :de)
  ensure
    I18n.enforce_available_locales = false
  end

  # (in a process of its own: what's included in Simple, as Rails does it, stays there)
  test "text: falls back" do
    code = <<~RUBY
      require "i18n"
      I18n::Backend::Simple.include(I18n::Backend::Fallbacks)
      I18n.fallbacks = [:en]
      I18n.backend.store_translations(:en, title: "Shops")
      I18n.backend.store_translations(:de, other: "x")
      print I18n.text(:title, :de)
    RUBY
    lib = File.expand_path("../lib", __dir__)
    assert_equal "Shops", IO.popen([RbConfig.ruby, "-I#{lib}", "-e", code], &:read)
  end

  test "text: nil with a backend that has a way of its own" do
    I18n.backend = Class.new(I18n::Backend::Simple) { def translate(*) = super.upcase }.new
    store_translations(:en, title: "Shops")
    assert_equal [nil, "SHOPS"], [I18n.text(:title), I18n.t(:title)]
    I18n.backend = I18n::Backend::Chain.new(I18n::Backend::Simple.new)
    store_translations(:en, title: "Shops")
    assert_equal [nil, "Shops"], [I18n.text(:title), I18n.t(:title)]
  end

  test "text: makes no objects" do
    skip unless RUBY_ENGINE == "ruby"
    100.times { I18n.text(:title) }
    before = GC.stat(:total_allocated_objects)
    1_000.times { I18n.text(:title) }
    assert_operator GC.stat(:total_allocated_objects) - before, :<, 100
  end
end
