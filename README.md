# slim-i18n

A smaller and faster [i18n](https://github.com/ruby-i18n/i18n) for Ruby, with the same API for what applications use.

**Early days.** It passes i18n's own tests for what it includes, but no application uses it yet, and there's no release.

## What's different from i18n

- **Speed:** a text is split at its placeholders once, and kept. On CRuby 4.1-dev with YJIT, against i18n 1.15.2
  (`bench/calls.rb`, with fallbacks, on a busy laptop):

  | | i18n | slim-i18n |
  |---|---:|---:|
  | `t("shop.title")` | 1,610 ns, 12 objects | 319 ns, 3 objects |
  | with `%{name}` | 3,185 ns, 21 objects | 481 ns, 4 objects |
  | with `count:` | 3,296 ns, 21 objects | 497 ns, 4 objects |
  | with `default: [:other, "Name"]` | 4,394 ns, 36 objects | 745 ns, 8 objects |
  | `l(time)` with names of days and months | 7,710 ns, 46 objects | 3,370 ns, 27 objects |

- **The same answers.** The fast way answers only what it's sure of; everything else (procs, links, errors, a backend with
  methods of its own) goes the way it does in i18n. The tests compare the two over thousands of combinations.
- **The locale is a Symbol in the fiber's storage**, and the configuration around it is shared. A thread or fiber starts
  with the locale of the one that made it, and can't change another's.
- **Stored translations are frozen tables.** Change them with `store_translations`, not in place.
- **Fixes that are open pull requests of i18n**, taken in their authors' names (see the log): numbers 754, 755, 768, 769, 770, 771,
  773, 774 and 775. What 753 fixes can't happen here, nor 767 unless you wrap a `Config` made by hand.
- **Not included:** the `Cache`, `CacheFile`, `Cascade`, `Flatten`, `Gettext`, `InterpolationCompiler`, `KeyValue`, `LazyLoadable`,
  `Memoize` and `Metadata` backends. Naming one raises an error that says so. Backends of your own work, and those of gems.
- **No dependencies**, and Ruby 3.2 or later (JRuby 10).

## Using it

Rails depends on a gem called `i18n`. Bundler 4.1 can put another in its place, for each gem that asks for it:

```ruby
gem "slim-i18n", github: "sampokuokkanen/slim-i18n"
override "i18n", with: "slim-i18n", in: "activesupport"
```

Tested on CRuby and JRuby; [RuBEAM](https://github.com/sampokuokkanen/RuBEAM) is next.

## Tests

`bundle exec rake test`. They're i18n's, and need minitest only.

## Licence

MIT. The parts and tests taken from i18n are the Ruby I18n team's, under the same licence.
