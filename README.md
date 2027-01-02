# slim-i18n

A smaller and faster [i18n](https://github.com/ruby-i18n/i18n) for Ruby, with the same API for what applications use.

**Early days.** It passes i18n's own tests for what it includes (but one: texts are frozen here), and Rails' tests about texts, but no application uses it yet.

## What's different from i18n

- **Speed:** the texts of a locale are split at their placeholders when it's first used, and kept under their whole keys. On CRuby 4.1-dev with YJIT, against i18n 1.15.2
  (`bench/calls.rb`, with fallbacks, M1 Pro, load average 4):

  | | i18n | slim-i18n |
  |---|---:|---:|
  | `t("shop.title")` | 1,579 ns, 12 objects | 312 ns, 2 objects |
  | with `%{name}` | 3,118 ns, 21 objects | 492 ns, 4 objects |
  | with `count:` | 3,240 ns, 21 objects | 484 ns, 4 objects |
  | with `default: [:other, "Name"]` | 4,336 ns, 36 objects | 1,010 ns, 7 objects |
  | `l(time)` with names of days and months | 7,555 ns, 46 objects | 3,413 ns, 26 objects |

  One of the objects is the key, `"shop.title"`: with a Symbol, or `# frozen_string_literal: true`, `t` makes one only.

- **The same answers.** The fast way answers only what it's sure of; everything else (procs, links, errors, a backend with
  methods of its own) goes the way it does in i18n. The tests compare the two over thousands of combinations.
- **Texts are frozen**, as literals are with `# frozen_string_literal: true`. i18n makes a copy for each call; here you get the
  text that's kept. Code that changes one in place raises a `FrozenError`, and needs a copy of its own:

  ```ruby
  t("shop.title") << "!"     # FrozenError
  t("shop.title") + "!"      # a new String
  (+t("shop.title")) << "!"  # a copy, which can be changed
  ```

  So are a text with values filled in (`%{name}`), the texts in an Array or a Hash, and a `default:` that `t` gives back, as a
  copy: your own String stays as it was.
- **The locale is a Symbol in the fiber's storage**, and the configuration around it is shared. A thread or fiber starts
  with the locale of the one that made it, and can't change another's.
- **`I18n.locale_changed`** is called each time a fiber's locale or configuration has been set. It does nothing: a framework that keeps
  something by the locale can define it.
- **Stored translations are frozen tables.** Change them with `store_translations`, not in place. A backend has only a number;
  what it holds is in one table that every change replaces, so readers need no lock.
- **`with_locale` leaves nothing behind:** i18n leaves the locale from before it set, and doesn't see a new `default_locale` after.
- **Fixes that are open pull requests of i18n**, taken in their authors' names (see the log): numbers 754, 755, 768, 769, 770, 771,
  773, 774 and 775. What 753 fixes can't happen here, nor 767 unless you wrap a `Config` made by hand.
- **Not included:** the `Cache`, `CacheFile`, `Cascade`, `Flatten`, `Gettext`, `InterpolationCompiler`, `KeyValue`, `LazyLoadable`,
  `Memoize` and `Metadata` backends. Naming one raises an error that says so. Backends of your own work, and those of gems.
- **No dependencies**, and Ruby 3.2 or later (JRuby 10).

## Using it

Rails depends on a gem called `i18n`. Bundler 4.1 can put another in its place, for each gem that asks for it:

```ruby
gem "slim-i18n"
override "i18n", with: "slim-i18n", in: "activesupport"
```

### `I18n.text`

`I18n.text("shop.title")` gives a text that needs nothing filled in, by its whole key, and makes no objects, unless the text comes from
a fallback. A second argument is the locale. It gives nil for everything else, also when there is a translation (one with `%{name}`, plural forms, a list, a missing key), and
only `translate` knows then: `I18n.text(key) || I18n.t(key)` is the same as `I18n.t(key)`, unless something is put around `I18n.translate`.

### Faster views in Rails

Optional, in `config/application.rb` after Rails is required:

```ruby
require "i18n/rails"
```

`t("shop.title")` and `t(".title")` in a view then ask `I18n.text` first, and go Rails' own way when it has no answer. On CRuby 4.1.0 with
YJIT and a frozen key, with fallbacks:

| in a view | i18n | slim-i18n | with `i18n/rails` |
|---|---:|---:|---:|
| `t("shop.title")` | 2,624 ns, 16 objects | 818 ns, 3 objects | 449 ns, 1 object |
| `t(".title")` | 2,860 ns, 17 objects | 991 ns, 4 objects | 598 ns, 2 objects |
| `t(".bold_html")` | 3,259 ns, 19 objects | 1,362 ns, 6 objects | 672 ns, 3 objects |
| with `%{name}` | 4,860 ns, 24 objects | 1,004 ns, 4 objects | 1,120 ns, 5 objects |

Calls with options cost a little more. What's put around `I18n.translate`, to log the keys that are used for example, doesn't see the
texts found this way: leave the patch out if you need that. It leaves itself out when an
app or a gem has changed the `t` or `translate` of `ActionView::Helpers::TranslationHelper` itself by the time Action View loads; one in
your own helpers is called as before. Tested with Rails 7.0 to 8.1.

Tested on CRuby and JRuby. The same code runs on [RuBEAM](https://github.com/sampokuokkanen/RuBEAM), where objects are values
and each thread has its own memory: `t("shop.title")` takes 0.8 µs there, 5.5 with i18n.

## Tests

`bundle exec rake test`. They're i18n's, and need minitest only. Those of `i18n/rails` need Action View:
`BUNDLE_GEMFILE=gemfiles/rails.gemfile bundle exec rake test:rails`.

## Licence

MIT. The parts and tests taken from i18n are the Ruby I18n team's, under the same licence.
