# slim-i18n

A faster [i18n](https://github.com/ruby-i18n/i18n) for Ruby, with the same API for what applications use. In a Rails view, with
fallbacks, against i18n 1.15.2. The last column is with slim-i18n's own patch for Rails, which is [optional](#the-patch-for-rails):

| | i18n | slim-i18n | slim-i18n with its Rails patch |
|---|---:|---:|---:|
| `t("shop.title")` | 2,210 ns, 16 objects | 687 ns, 3 objects | 362 ns, 1 object |
| `t(".title")` | 2,405 ns, 17 objects | 800 ns, 4 objects | 455 ns, 2 objects |
| `t(".bold_html")` | 2,986 ns, 20 objects | 1,261 ns, 7 objects | 556 ns, 3 objects |
| with `%{name}` | 4,057 ns, 24 objects | 830 ns, 4 objects | 910 ns, 5 objects |
| with `count:` | 4,095 ns, 23 objects | 860 ns, 5 objects | 957 ns, 6 objects |
| with `default: [:other, "Name"]`, none found | 7,862 ns, 63 objects | 2,992 ns, 16 objects | 3,139 ns, 17 objects |
| `l(time)` with names of days and months | 8,490 ns, 47 objects | 1,631 ns, 9 objects | 1,594 ns, 9 objects |

(`bench/views.rb`: Action View 8.1, CRuby 4.1.0 with YJIT, M1 Pro, frozen string literals.) Without Rails, `I18n.t("shop.title")` takes
312 ns, and 1,579 with i18n (`bench/calls.rb`).

Texts are split at their placeholders once, and kept under their whole keys. What that can't answer (procs, links, errors, your own
backends) goes the way it does in i18n. It passes i18n's own tests for what it includes (but one: texts are frozen here), and one Rails
application runs on it in production.

## Installing

Ruby 3.2 or later, or JRuby 10. For Rails, Bundler 4.1 puts it in the place of `i18n`, with a line for each gem that asks for that:

```ruby
gem "slim-i18n"
override "i18n", with: "slim-i18n", in: "activesupport"
override "i18n", with: "slim-i18n", in: "rails-i18n" # if you have it
```

If `Gemfile.lock` still has a version of `i18n` itself, such as `i18n (1.15.2)`, another gem needs a line too.

### The patch for Rails

It's part of slim-i18n, not of i18n or Rails, and is off until you ask for it, in `config/application.rb` after Rails is required:

```ruby
require "i18n/rails"
```

It goes in front of `t` in Rails' views, which then asks `I18n.text` first. Leave it out if something is put around `I18n.translate`, to
log the keys that are used for example: it doesn't see these texts. Tested with Rails 7.0 to 8.1.

## `I18n.text`

The text under a whole key, without making an object. It's nil when there's something to fill in, or no text:

```ruby
I18n.text("shop.title")       # => "Shops"
I18n.text("shop.title", :de)  # => "Läden"
I18n.text(key) || I18n.t(key) # for any key
```

## What's different from i18n

- **Texts are frozen.** i18n makes a copy for each call; here you get the text that's kept:

  ```ruby
  t("shop.title") << "!"     # FrozenError
  t("shop.title") + "!"      # a new String
  (+t("shop.title")) << "!"  # a copy, which can be changed
  ```

- **Not included:** the `Cache`, `CacheFile`, `Cascade`, `Flatten`, `Gettext`, `InterpolationCompiler`, `KeyValue`, `LazyLoadable`,
  `Memoize` and `Metadata` backends. Naming one raises an error that says so. Backends of your own work, and those of gems.
- **The locale is kept in the fiber's storage.** A thread or fiber starts with the locale of the one that made it, and can't change another's.
- **Stored translations change only through `store_translations`.** They're Ruby Hashes in memory, as in i18n, but writing into
  `I18n.backend.translations` yourself raises a `FrozenError`, or `t` may not see the change. Instead:

  ```ruby
  I18n.backend.store_translations(:en, shop: { title: "Stores" })
  ```

- **`l` usually doesn't call `I18n.translate`** for its formats and the names of days and months, only when they need it (a Proc, a missing
  one, options given to `l`). What's put around `translate`, to log the keys that are used for example, doesn't see the others.
- **`I18n.locale_changed`** is called when a fiber's locale has been set, for a framework to define.
- **Fixes that are open pull requests of i18n**, in their authors' names: 754, 755, 768, 769, 770, 771, 773, 774 and 775.

## Tests

`bundle exec rake test`, and for the Rails patch: `BUNDLE_GEMFILE=gemfiles/rails.gemfile bundle exec rake test:rails`.

It also runs on [RuBEAM](https://github.com/sampokuokkanen/RuBEAM).

## Licence

MIT. The parts and tests taken from i18n are the Ruby I18n team's, under the same licence.
