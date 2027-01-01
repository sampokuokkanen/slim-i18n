require 'test_helper'
# (before Action View, as in config/application.rb)
require 'i18n/rails'
require 'uri' # (Action View 7.2 uses it and doesn't require it)
require 'action_view'

# t in a view with I18n::ViewTexts, against Rails' own
class I18nViewTextsTest < I18n::TestCase
  HELPER = ActionView::Helpers::TranslationHelper
  RAILS_OWN = ActionView::Base.instance_method(:translate).super_method

  TEXTS = { shop: { title: "Shops", hello: "Hi %{name}", bold_html: "<b>x</b>", html: "<i>", hello_html: "<b>%{name}</b>", list: %w[a b], list_html: %w[<a> <b>],
                    html_page: "<p>", things: { one: "a thing", other: "%{count} things" }, empty: "", number: 5 } }.freeze
  KEYS = %w[title hello bold_html html hello_html list list_html html_page things empty number missing missing_html].flat_map { |k| ["shop.#{k}", :"shop.#{k}", ".#{k}"] }
    .push(nil, "", :shop, "shop", ["shop.title", ".bold_html"], "shop.title".html_safe).freeze
  OPTIONS = [{}, { name: "<Ann>" }, { count: 2 }, { default: "D" }, { default: :"shop.title" }, { locale: :de }, { raise: true }, { scope: :shop }].freeze

  def setup
    super
    @view = ActionView::Base.with_empty_template_cache.empty
    @view.instance_variable_set(:@virtual_path, "shop")
    store_translations(:en, TEXTS)
    store_translations(:de, shop: { title: "Läden" })
  end

  test "the helper of Rails is behind it" do
    assert_equal [I18n::ViewTexts, HELPER], [@view.method(:t).owner, RAILS_OWN.owner]
  end

  test "the same answers as Rails' own" do
    KEYS.product(OPTIONS, [nil, ->(text, key) { [text, key] }]) do |key, options, block|
      expected = answer { RAILS_OWN.bind_call(@view, key, **options, &block) }
      assert_equal expected, answer { @view.translate(key, **options, &block) }, [key, options, block].inspect
      assert_equal expected, answer { @view.t(key, **options, &block) }, [key, options, block].inspect
    end
  end

  test "a text comes without I18n.translate, and is safe HTML when its key says so" do
    I18n.expects(:translate).never
    assert_equal ["Shops", "Shops"], [@view.t("shop.title"), @view.t(".title")]
    refute_predicate @view.t("shop.title"), :html_safe?
    assert_predicate @view.t(".bold_html"), :html_safe?
  end

  test "an error when .key has no path" do
    @view.instance_variable_set(:@virtual_path, nil)
    assert_raises(RuntimeError) { @view.t(".title") }
  end

  private

  def answer
    described(yield)
  rescue StandardError => e
    [e.class, e.message]
  end

  def described(value) = Array === value ? value.map { |v| described(v) } : [value.class, value, value.html_safe?]
end
