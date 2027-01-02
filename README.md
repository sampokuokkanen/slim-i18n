# slim-i18n

A smaller and faster [i18n](https://github.com/ruby-i18n/i18n) for Ruby, with the same API for what applications use.
`I18n.t`, `I18n.l`, your locale files and Rails' helpers work as they did; `t("shop.title")` in a view takes
a third of the time, or a sixth with an optional patch.

It passes i18n's own tests for what it includes (but one: texts are frozen here), and Rails' tests about texts. One Rails
application runs on it in production, in six languages, since January 2027.

## Installing

Ruby 3.2 or later (or JRuby 10). It has no dependencies.

Without Rails, or any other gem that depends on `i18n`, it's one line: `gem "slim-i18n"`.

Rails depends on a gem called `i18n`, and so do others. Bundler 4.1 or later can put slim-i18n in its place, with a line for each gem that asks for it:

```ruby
gem "slim-i18n"
override "i18n", with: "slim-i18n", in: "activesupport"
override "i18n", with: "slim-i18n", in: "rails-i18n" # if you have it
```

After `bundle install`, `Gemfile.lock` should have no version of `i18n` itself, such as `i18n (1.15.2)`. If it does, another gem that
lists `i18n` below its name there needs a line too.

Two things to look for in your application:

- code that changes a text in place, as [texts are frozen](#texts-are-frozen);
- a backend that's [not included](#not-included).

## Speed

In a Rails view, with fallbacks, against i18n 1.15.2. The last column is with the [optional patch](#faster-views-in-rails):

| | i18n | slim-i18n | with `i18n/rails` |
|---|---:|---:|---:|
| `t("shop.title")` | 2,138 ns, 16 objects | 652 ns, 3 objects | 349 ns, 1 object |
| `t(".title")` | 2,284 ns, 17 objects | 751 ns, 4 objects | 439 ns, 2 objects |
| `t(".bold_html")` | 2,924 ns, 20 objects | 1,187 ns, 7 objects | 553 ns, 3 objects |
| with `%{name}` | 3,921 ns, 24 objects | 773 ns, 4 objects | 869 ns, 5 objects |
| with `count:` | 3,927 ns, 23 objects | 840 ns, 5 objects | 925 ns, 6 objects |
| with `default: [:other, "Name"]`, none found | 7,704 ns, 63 objects | 10,375 ns, 70 objects | 10,461 ns, 71 objects |
| `l(time)` with names of days and months | 8,027 ns, 47 objects | 3,602 ns, 27 objects | 3,631 ns, 27 objects |

(`bench/views.rb`: Action View 8.1, CRuby 4.1.0 with YJIT, M1 Pro, `# frozen_string_literal: true`.) A missing key with a default is slower in a
view: Rails looks each key up with a number as the default, which the fast way doesn't answer. `I18n.t` itself is faster there too.

Without Rails, `I18n.t("shop.title")` takes 312 ns, and 1,579 with i18n (`bench/calls.rb`).

The texts of a locale are split at their placeholders when it's first used, and kept under their whole keys. The fast way answers only
what it's sure of. Everything else (procs, links, errors, a backend with methods of its own) goes the way it does in i18n, and the tests
compare the two over thousands of combinations.

### Faster views in Rails

Optional, in `config/application.rb` after Rails is required:

```ruby
require "i18n/rails"
```

`t("shop.title")` and `t(".title")` in a view then ask [`I18n.text`](#i18ntext) first, and go Rails' own way when it has no answer.
Calls with options cost a little more.

Leave it out if something is put around `I18n.translate`, to log the keys that are used for example: it doesn't see the texts found
this way. It leaves itself out when an app or a gem has changed the `t` or `translate` of `ActionView::Helpers::TranslationHelper`
itself by the time Action View loads. One in your own helpers is called as before. Tested with Rails 7.0 to 8.1.

### `I18n.text`

`I18n.text("shop.title")` gives a text that needs nothing filled in, by its whole key, and makes no objects, unless the text comes from
a fallback. A second argument is the locale.

It gives nil for everything else, also when there is a translation (one with `%{name}`, plural forms, a list). Ask `t` then:

```ruby
I18n.text(key) || I18n.t(key) # the same as I18n.t(key), unless something is put around I18n.translate
```

## What's different from i18n

### Texts are frozen

As literals are with `# frozen_string_literal: true`. i18n makes a copy for each call; here you get the text that's kept. Code that
changes one in place raises a `FrozenError`, and needs a copy of its own:

```ruby
t("shop.title") << "!"     # FrozenError
t("shop.title") + "!"      # a new String
(+t("shop.title")) << "!"  # a copy, which can be changed
```

So are a text with values filled in (`%{name}`), the texts in an Array or a Hash, and a `default:` that `t` gives back, as a copy: your
own String stays as it was.

### Not included

The `Cache`, `CacheFile`, `Cascade`, `Flatten`, `Gettext`, `InterpolationCompiler`, `KeyValue`, `LazyLoadable`, `Memoize` and `Metadata`
backends. Naming one raises an error that says so. Backends of your own work, and those of gems: gettext_i18n_rails does from 0.2.0 on.

### Locales, threads and fibers

- **The locale is a Symbol in the fiber's storage**, and the configuration around it is shared. A thread or fiber starts with the locale
  of the one that made it, and can't change another's.
- **`with_locale` leaves nothing behind.** i18n leaves the locale from before it set, and doesn't see a new `default_locale` after.
- **`I18n.locale_changed`** is called each time a fiber's locale or configuration has been set. It does nothing: a framework that keeps
  something by the locale can define it.

### Stored translations

They're frozen tables: change them with `store_translations`, not in place. A backend has only a number; what it holds is in one table
that every change replaces, so readers need no lock.

### Fixes

Open pull requests of i18n, taken in their authors' names (see the log): numbers 754, 755, 768, 769, 770, 771, 773, 774 and 775. What 753
fixes can't happen here, nor 767 unless you wrap a `Config` made by hand.

## RuBEAM

The same code runs on [RuBEAM](https://github.com/sampokuokkanen/RuBEAM), where objects are values and each thread has its own memory:
`t("shop.title")` takes 0.8 µs there, 5.5 with i18n.

## Tests

`bundle exec rake test`, on CRuby and JRuby. They're i18n's, and need minitest only. Those of `i18n/rails` need Action View:
`BUNDLE_GEMFILE=gemfiles/rails.gemfile bundle exec rake test:rails`.

## Licence

MIT. The parts and tests taken from i18n are the Ruby I18n team's, under the same licence.
