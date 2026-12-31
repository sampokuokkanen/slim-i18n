require 'test_helper'

class I18nMiddlewareTest < I18n::TestCase
  def setup
    super
    I18n.default_locale = :fr
    @app = DummyRackApp.new
    @middleware = I18n::Middleware.new(@app)
  end

  test "a configuration set for a request is gone after it" do
    I18n.config = mine = I18n::Config.new
    @middleware.call({})
    refute_same mine, I18n.config
  end

  test "successfully resets i18n locale to default locale by defining new config" do
    @middleware.call({})

    assert_equal :fr, I18n.locale
  end
end
