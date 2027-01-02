require 'test_helper'

# The kept texts (Backend::Quick) against the general code, which i18n's own tests check
class I18nQuickTest < I18n::TestCase
  class Plain < I18n::Backend::Simple; end
  class WithFallbacks < I18n::Backend::Simple; include I18n::Backend::Fallbacks; end
  class WithRules < I18n::Backend::Simple; include I18n::Backend::Pluralization; end
  class WithBoth < I18n::Backend::Simple
    include I18n::Backend::Pluralization
    include I18n::Backend::Fallbacks
  end

  TEXTS = {
    en: {
      plain: "Plain", empty: "", named: "Hi %{name}, %{name}!", two: "%{a}%{b}", percent: "100%% of %{name}", only_percent: "100%%",
      printf: "%<count>.2f", pipe: "%{a|b}", reserved: "%{scope} and %{name}", number: 5, yes: true, no: false, list: ["%{name}", "b"],
      link: :"deep.er", linked: :deep, broken: :"not.there", called: ->(key, **values) { "#{key} #{values.keys}" },
      things: { zero: "none", one: "one thing", other: "%{count} things" }, no_one: { other: "%{count}" }, only_one: { one: "1" },
      nil_zero: { zero: nil, one: "a", other: "b" }, called_form: { one: ->(*, **) { "x" }, other: :plain },
      attributed: { attributes: { a: "b" }, one: "o", other: "p" },
      deep: { er: "Deeper", named: "%{name} below", "1": "one", 2 => "two" }, "dotted.key": "never found",
      i18n: { plural: { rule: ->(n) { n == 1 ? :one : (n == 2 ? :two : :other) } } }
    },
    de: { plain: "Einfach", things: { one: "ein Ding", other: "%{count} Dinge" }, named: "Hallo %{name}", i18n: { plural: { rule: ->(n) { n == 1 ? :one : :other } } } },
    "de-AT": { plain: "Eh einfach" }
  }.freeze

  KEYS = [:plain, "plain", :empty, :named, :two, :percent, :only_percent, :printf, :pipe, :reserved, :number, :yes, :no, :list, :link, :linked,
          "linked.er", :broken, :called, :things, "things.one", :no_one, :only_one, :nil_zero, :called_form, :attributed, "deep.er", :"deep.er", :"deep..er", "deep.named",
          "deep.1", "deep.2", :"dotted.key", :missing, "deep.missing", "plain.below", "", nil, 1].freeze

  OPTIONS = [{}, { name: "Ann" }, { name: nil }, { name: :sym, other: 1 }, { name: ->(_) { "called" } }, { a: 1, b: "%{a}" }, { "a|b": 1 }, { count: 0 }, { count: 1 },
             { count: 2, name: "x" }, { count: 1.0 }, { count: nil }, { count: "1" }, { default: "D %{name}", name: "x" }, { default: :plain }, { default: [:missing, :plain] },
             { default: [:missing, "S"] }, { default: [:missing, "S %{name}"], name: 1 }, { default: [:"deep.er", "S"], count: 2 }, { default: [:things, "S"], count: 2 }, { default: ["S", :plain] }, { default: [nil, :plain] }, { default: [] }, { default: :list }, { default: [:called, "S"] }, { default: "50%" }, { default: "S", fallback: false }, { default: :link, scope: :deep }, { default: [:er, "S"], scope: :deep }, { default: 5 }, { default: 5, count: 2, name: "x" }, { default: 5, fallback: false }, { default: [:missing, 5, "S"] }, { default: [:plain, 5] }, { default: -(2**60), scope: :deep }, { default: 5, deep_interpolation: true, name: "x" }, { default: 1.5 }, { default: false }, { default: ->(*, **) { "p" } }, { raise: true }, { default: nil }, { default: "" }, { scope: :deep }, { scope: [:deep] }, { scope: "deep", name: "x" }, { scope: nil }, { scope: [] },
             { separator: "|" }, { resolve: false }, { skip_interpolation: true, name: "x" }, { deep_interpolation: true, name: "x" },
             { fallback: false }, { fallback: true, name: "x" }, { format: :a }, { object: 1 }].freeze

  [Plain, WithFallbacks, WithRules, WithBoth].each do |backend|
    test "#{backend}: the same answers as the general code" do
      quick, general = backend.new, backend.new
      # (a method of its own sends it to the general code)
      def general.lookup(...) = super
      [quick, general].each { |b| TEXTS.each { |locale, texts| b.store_translations(locale, texts) } }
      kept = 0

      %i[en de de-AT fr].push("de").each do |locale|
        KEYS.product(OPTIONS) do |key, options|
          expected = answer(general, locale, key, options)
          2.times { assert_equal expected, answer(quick, locale, key, options), [locale, key, options].inspect }
          kept += 1 if quick_answer(quick, locale, key, options)
          assert_nil quick_answer(general, locale, key, options)
        end
      end
      # (or this would test nothing)
      assert_operator kept, :>, 400
    end
  end

  DATES = {
    en: {
      date: { formats: { default: "%Y-%m-%d", long: "%A, %B %d", odd: "%^a %%a %^B%%", named: "%b %{x}", called: ->(date, **) { "%b #{date.year}" }, linked: :"date.formats.long", number: 5, scoped: "%d" },
              day_names: %w[Sunday Monday Tuesday Wednesday Thursday Friday Saturday], abbr_day_names: %w[Sun Mon Tue Wed Thu Fri Sat],
              month_names: [nil, "January", "February"], abbr_month_names: [nil, "Jan", "Feb"] },
      time: { formats: { default: "%a, %d %b %Y", short: "%H:%M", half: "%I %p %P %^p %^P", only_en: "%B" }, am: "am", pm: "Pm" },
      mine: { date: { formats: { default: "mine %b" } } }
    },
    de: { date: { formats: { default: "%d. %B" }, month_names: [nil, "Januar", :other], abbr_month_names: ->(*, format:, **) { [nil, format, "Feb."] } },
          time: { formats: { default: "%d. %b %P" }, am: ->(*, **) { "Vorm" } } }
  }.freeze

  [Plain, WithFallbacks].each do |backend|
    test "#{backend}: the same dates as the general code" do
      quick, general = backend.new, backend.new
      def general.lookup(...) = super
      [quick, general].each { |b| DATES.each { |locale, texts| b.store_translations(locale, texts) } }
      objects = [Time.utc(2026, 1, 2, 3), Time.utc(2026, 2, 7, 15), Date.new(2026, 1, 4), DateTime.new(2026, 2, 1, 12), Time.utc(2026, 3, 1), nil, 1]
      formats = [nil, :default, :long, :odd, :named, :called, :linked, :number, :scoped, :short, :half, :only_en, :missing, "%a %b", "%A %^a %B %^b", "%p %P", "%%p", "%d", "", "%Y %e"]
      options = [{}, { x: 1 }, { scope: :mine }, { default: "%d" }, { fallback: false }, { count: 1 }, { separator: "|" }]

      [:en, :de, :fr, "de"].product(objects, formats, options) do |locale, object, format, given|
        expected, got = [general, quick].map do |b|
          I18n.backend = b
          I18n.l(object, locale: locale, format: format, **given)
        rescue StandardError => e
          [e.class, e.message]
        end
        assert_equal expected, got, [locale, object, format, given].inspect
      end
    end
  end

  test "a date's format and names come without I18n.translate" do
    I18n.backend = Plain.new
    DATES.each { |locale, texts| I18n.backend.store_translations(locale, texts) }
    I18n.expects(:translate).never
    I18n.expects(:t).never
    assert_equal ["Fri, 02 Jan 2026", "Friday, January 02", "03 AM am AM am"],
                 [I18n.l(Time.utc(2026, 1, 2)), I18n.l(Date.new(2026, 1, 2), format: :long), I18n.l(Time.utc(2026, 1, 2, 3), format: :half)]
  end

  test "a text is frozen and always the same one; with values filled in it's a new String, frozen too" do
    I18n.backend.store_translations(:en, a: "a", b: "%{x}b", c: { one: +"one", other: "%{count}" })
    assert_raises(FrozenError) { I18n.t(:a) << "!" }
    assert_same I18n.t(:a), I18n.t(:a) if RUBY_ENGINE == "ruby"
    assert_predicate I18n.t(:c, count: 1), :frozen?
    2.times do
      (+I18n.t(:a)) << "!"
      [I18n.t(:b, x: 1), I18n.t(:c, count: 2)].each do |text|
        assert_raises(FrozenError) { text << "!" }
        (+text) << "!"
      end
    end
    assert_equal %w[a 1b 2], [I18n.t(:a), I18n.t(:b, x: 1), I18n.t(:c, count: 2)]
  end

  test "the texts in an Array or a Hash are frozen, and the caller's own aren't" do
    data = { list: [+"a", [+"%{x}"]], tree: { one: +"c", more: { "two" => +"d" } } }
    I18n.backend.store_translations(:en, data)
    texts = [I18n.t(:list), I18n.t(:list, x: 1), I18n.t(:tree), I18n.t("tree.more")]
    assert(strings(I18n.t(:tree, x: 1, deep_interpolation: true)).all?(&:frozen?))
    assert_equal [["a", ["%{x}"]], ["a", ["1"]], { one: "c", more: { two: "d" } }, { two: "d" }], texts
    found = texts.flat_map { |text| strings(text) }
    assert_equal 7, found.size
    assert(found.all?(&:frozen?), found.reject(&:frozen?).inspect)
    assert(strings(data).none?(&:frozen?))
  end

  test "a default is frozen, and the caller's own String isn't" do
    [{}, { separator: "|" }].each do |options|
      mine = +"mine"
      text = I18n.t(:missing, default: mine, **options)
      assert_equal "mine", text
      assert_predicate text, :frozen?
      refute_predicate mine, :frozen?
    end
  end

  # (Rails' views look each key up with an Integer as the default, and give the last default without a key)
  test "a default that's an Integer, and one without a key, come from the kept texts" do
    [Plain, WithFallbacks].each do |backend|
      b = backend.new
      b.store_translations(:en, plain: "Plain")
      assert_equal [5, 5, "S", "Plain"], [[:missing, 5], [:missing, [:none, 5]], [nil, ["S"]], [nil, :plain]].map { |key, default| quick_answer(b, :en, key, { default: default }) }
      assert_nil quick_answer(b, :en, nil, {})
    end
  end

  test "no locale is an error, with a key, a default or neither" do
    [[:plain, {}], [:plain, { default: "S" }], [nil, { default: "S" }], [nil, { default: 5 }]].each do |key, options|
      assert_raises(I18n::InvalidLocale, [key, options].inspect) { Plain.new.translate(nil, key, options) }
    end
  end

  test "a store, a reload, a separator and new methods are noticed" do
    I18n.backend.store_translations(:en, a: "1", deep: { b: "2" })
    assert_equal ["1", "2"], [I18n.t(:a), I18n.t("deep.b")]
    I18n.backend.store_translations(:en, a: "3")
    assert_equal "3", I18n.t(:a)
    I18n.default_separator = "|"
    assert_equal "2", I18n.t("deep|b")
    I18n.default_separator = "."
    I18n.backend.define_singleton_method(:lookup) { |*| "mine" }
    assert_equal "mine", I18n.t(:a)
    I18n.backend = Plain.new
    I18n.backend.store_translations(:en, a: "1")
    assert_equal "1", I18n.t(:a)
    I18n.backend.extend(Module.new { def lookup(*) = "extended" })
    assert_equal "extended", I18n.t(:a)
  end

  test "the version is another one after each change, and for each backend" do
    I18n.backend.reload!
    assert_nil I18n.backend.translations_version
    I18n.eager_load!
    versions = [I18n.backend.translations_version]
    I18n.t(:a)
    assert_equal versions.last, I18n.backend.translations_version
    I18n.backend.store_translations(:en, a: "1")
    versions << I18n.backend.translations_version
    I18n.default_separator = "|"
    versions << I18n.backend.translations_version
    versions << Plain.new.tap(&:eager_load!).translations_version
    assert_equal versions.uniq, versions
  end

  test "a copy of a backend has the translations, and changes of its own" do
    I18n.backend.store_translations(:en, a: "1")
    copy = I18n.backend.dup
    copy.store_translations(:en, a: "2")
    I18n.backend.store_translations(:en, b: "3")
    assert_equal ["1", "2", nil], [I18n.t(:a), copy.translate(:en, :a), copy.translate(:en, :b, default: nil)]
  end

  test "a backend and its copies keep their translations when the others are gone" do
    original = Plain.new
    original.store_translations(:en, a: "1")
    gone = ->(copied) { 50.times { original.public_send(copied).store_translations(:en, a: "2") } }
    gone.(:dup)
    gone.(:clone)
    copies = 50.times.map { Plain.new.tap { |backend| backend.store_translations(:en, a: "3") }.dup }
    GC.start
    Plain.new # (what's gone is let go of when something new is held)
    assert_equal "1", original.translate(:en, :a)
    assert_equal ["3"], copies.map { |copy| copy.translate(:en, :a) }.uniq
  end

  test "what a backend holds goes with it" do
    held = I18n::Held.instance_variable_get(:@contents)
    50.times { Plain.new.store_translations(:en, a: "a") }
    GC.start
    Plain.new
    left = I18n::Held.instance_variable_get(:@contents).size - held.size
    assert_operator left, :<, 40 if RUBY_ENGINE == "ruby"
  end

  test "a translate of a subclass runs first" do
    I18n.backend = Class.new(Plain) { def translate(*) = super.upcase }.new
    I18n.backend.store_translations(:en, a: "a")
    assert_equal "A", I18n.t(:a)
  end

  test "other placeholders, set before or after a text was kept" do
    I18n.backend.store_translations(:en, a: "%{x} {{x}}")
    assert_equal "1 {{x}}", I18n.t(:a, x: 1)
    I18n.config.interpolation_patterns << /\{\{(\w+)\}\}/
    assert_equal "1 1", I18n.t(:a, x: 1)
    I18n.config.interpolation_patterns.pop
    assert_equal "1 {{x}}", I18n.t(:a, x: 1)
  end

  test "threads that store and read at once" do
    I18n.backend.store_translations(:en, fixed: "fixed", n: "0")
    readers = 4.times.map { Thread.new { 2_000.times.map { I18n.t(:fixed) + I18n.t(:n).to_i.to_s[0, 0] }.uniq } }
    50.times { |i| I18n.backend.store_translations(:en, n: i.to_s, "k#{i}": i.to_s) }
    assert_equal [["fixed"]] * 4, readers.map(&:value)
    assert_equal (0...50).map(&:to_s), (0...50).map { |i| I18n.t(:"k#{i}") }
  end

  private

  def quick_answer(backend, locale, key, options)
    backend.quick.translate(backend, locale, key, options)
  rescue I18n::InvalidPluralizationData
    nil # (raised by the same method as in the general code)
  end

  def strings(value)
    case value
    when String then [value]
    when Hash then value.values.flat_map { |v| strings(v) }
    when Array then value.flat_map { |v| strings(v) }
    end
  end

  def answer(backend, locale, key, options)
    I18n.backend = backend
    [catch(:exception) { backend.translate(locale, key, options.dup) }].map { |v| I18n::MissingTranslation === v ? [v.class, v.locale, v.key] : [v, (v.frozen? if String === v)] }
  rescue StandardError => e
    [e.class, e.message]
  end
end
