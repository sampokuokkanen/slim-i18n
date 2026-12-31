# frozen_string_literal: true

module I18n
  class Middleware

    def initialize(app)
      @app = app
    end

    def call(env)
      @app.call(env)
    ensure
      Fiber[:i18n_config] = nil
      Config::SHARED.fiber_locale = nil
    end

  end
end
