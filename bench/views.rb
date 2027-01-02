# frozen_string_literal: true

# What t and l cost in a view of Rails: ruby --yjit -Ilib bench/views.rb (PATCH=1: with i18n/rails).
# For the i18n gem, put its lib there instead: -I and the path of its lib
require "i18n"
require "i18n/backend/fallbacks"
require "i18n/rails" if ENV["PATCH"]
require "uri"
require "action_view"
I18n::Backend::Simple.include(I18n::Backend::Fallbacks)
I18n.fallbacks = [:en]
I18n.enforce_available_locales = true
I18n.eager_load! # (Rails' own texts first: they have a format for times too)
I18n.backend.store_translations(:en, shop: { title: "Shops", bold_html: "<b>x</b>", hi: "Hello %{name}", items: { one: "one item", other: "%{count} items" } }, date: { formats: { default: "%Y-%m-%d" }, abbr_day_names: %w[Sun Mon Tue Wed Thu Fri Sat], abbr_month_names: [nil, *%w[Jan Feb Mar Apr May Jun Jul Aug Sep Oct Nov Dec]] }, time: { formats: { default: "%a, %d %b %Y" }, am: "am", pm: "pm" })

VIEW = ActionView::Base.with_empty_template_cache.empty
VIEW.instance_variable_set(:@virtual_path, "shop")
TIME = Time.new(2026, 1, 2)

def m(name, expected)
  got = yield
  abort "#{name}: #{got.inspect}" unless got == expected
  n = 20_000
  n.times { yield }
  a = GC.stat(:total_allocated_objects); 1000.times { yield }; a = (GC.stat(:total_allocated_objects) - a) / 1000.0
  best = 5.times.map { t = Process.clock_gettime(Process::CLOCK_MONOTONIC); n.times { yield }; (Process.clock_gettime(Process::CLOCK_MONOTONIC) - t) / n * 1e9 }.min
  puts "#{name.ljust(28)} #{best.round.to_s.rjust(6)} ns  #{a.round(1)} objects"
end
puts "#{I18n.const_defined?(:SLIM_VERSION) ? "slim-i18n #{I18n::SLIM_VERSION}" : "i18n #{I18n::VERSION}"}#{" with i18n/rails" if ENV["PATCH"]}, Action View #{ActionView.version}, Ruby #{RUBY_VERSION}"
m("t key", "Shops") { VIEW.t("shop.title") }
m("t .key", "Shops") { VIEW.t(".title") }
m("t .key_html", "<b>x</b>") { VIEW.t(".bold_html") }
m("t %{name}", "Hello x") { VIEW.t("shop.hi", name: "x") }
m("t count", "3 items") { VIEW.t("shop.items", count: 3) }
m("t default: [symbol, text]", "Name") { VIEW.t("shop.none", default: [:"shop.no", "Name"]) }
m("l time", "Fri, 02 Jan 2026") { VIEW.l(TIME) }
