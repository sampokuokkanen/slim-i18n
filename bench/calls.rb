# frozen_string_literal: true

# What the common calls cost: ruby --yjit -Ilib bench/calls.rb (GEM=1.15.2 without -Ilib: the i18n gem); FALLBACKS=1
gem "i18n", ENV["GEM"] if ENV["GEM"]
require "i18n"
require "i18n/backend/fallbacks"
if ENV["FALLBACKS"]
  I18n::Backend::Simple.include(I18n::Backend::Fallbacks)
  I18n.fallbacks = [:en]
end
I18n.enforce_available_locales = true
I18n.backend.store_translations(:en, shop: { title: "Shops", hi: "Hello %{name}", items: { one: "one item", other: "%{count} items" }, only_en: "x" }, date: { formats: { default: "%Y-%m-%d" }, abbr_day_names: %w[Sun Mon Tue Wed Thu Fri Sat], abbr_month_names: [nil, *%w[Jan Feb Mar Apr May Jun Jul Aug Sep Oct Nov Dec]] }, time: { formats: { default: "%a, %d %b %Y" }, am: "am", pm: "pm" })
I18n.backend.store_translations(:ja, shop: { title: "店" })
def m(name)
  yield
  n = 20_000
  n.times { yield }
  a = GC.stat(:total_allocated_objects); 1000.times { yield }; a = (GC.stat(:total_allocated_objects) - a) / 1000.0
  best = 5.times.map { t = Process.clock_gettime(Process::CLOCK_MONOTONIC); n.times { yield }; (Process.clock_gettime(Process::CLOCK_MONOTONIC) - t) / n * 1e9 }.min
  puts "#{name.ljust(28)} #{best.round.to_s.rjust(6)} ns  #{a.round(1)} objects"
end
puts I18n::VERSION
m("t plain") { I18n.t("shop.title") }
m("t symbol") { I18n.t(:"shop.title") }
m("t %{name}") { I18n.t("shop.hi", name: "x") }
m("t count") { I18n.t("shop.items", count: 3) }
m("t scope") { I18n.t(:title, scope: [:shop]) }
m("t default") { I18n.t("shop.none", default: "d") }
m("I18n.locale") { I18n.locale }
m("with_locale") { I18n.with_locale(:ja) { } }
d = Time.new(2026, 1, 2)
abort "a date without names" unless I18n.l(d) == "Fri, 02 Jan 2026"
m("l time") { I18n.l(d) }
m("(its strftime)") { d.strftime("%a, %d %b %Y") }
m("t default: [symbol, text]") { I18n.t("shop.none", default: [:"shop.no", "Name"]) }
m("t ja missing, fallback") { I18n.t("shop.only_en", locale: :ja) } if ENV["FALLBACKS"]
