# slim-i18n

A faster [i18n](https://github.com/ruby-i18n/i18n) for Ruby, with the same API for what applications use. In a Rails view, with
fallbacks, against i18n 1.15.2:

| | i18n | slim-i18n | with `i18n/rails` |
|---|---:|---:|---:|
| `t("shop.title")` | 2,138 ns, 16 objects | 652 ns, 3 objects | 349 ns, 1 object |
| `t(".title")` | 2,284 ns, 17 objects | 751 ns, 4 objects | 439 ns, 2 objects |
| `t(".bold_html")` | 2,924 ns, 20 objects | 1,187 ns, 7 objects | 553 ns, 3 objects |
| with `%{name}` | 3,921 ns, 24 objects | 773 ns, 4 objects | 869 ns, 5 objects |
| with `count:` | 3,927 ns, 23 objects | 840 ns, 5 objects | 925 ns, 6 objects |
| with `default: [:other, "Name"]`, none found | 7,704 ns, 63 objects | 10,375 ns, 70 objects | 10,461 ns, 71 objects |
| `l(time)` with names of days and months | 8,027 ns, 47 objects | 3,602 ns, 27 objects | 3,631 ns, 27 objects |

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

For the last column of the table, in `config/application.rb` after Rails is required:

```ruby
require "i18n/rails"
```

`t` in a view then asks `I18n.text` first. Leave it out if something is put around `I18n.translate`, to log the keys that are used for
example: it doesn't see these texts. Tested with Rails 7.0 to 8.1.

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

- **`I18n.locale_changed`** is called when a fiber's locale has been set, for a framework to define.
- **Fixes that are open pull requests of i18n**, in their authors' names: 754, 755, 768, 769, 770, 771, 773, 774 and 775.

## Tests

`bundle exec rake test`, and for `i18n/rails`: `BUNDLE_GEMFILE=gemfiles/rails.gemfile bundle exec rake test:rails`.

It also runs on [RuBEAM](https://github.com/sampokuokkanen/RuBEAM).

## Licence

MIT. The parts and tests taken from i18n are the Ruby I18n team's, under the same licence.
