# slim-i18n

A smaller and faster [i18n](https://github.com/ruby-i18n/i18n) for Ruby, with the same API for what applications use.

**Not usable yet.** This is where it will be written.

## What it's meant to be

- **Fast where it's called most:** `I18n.t` and `I18n.l` read finished texts, kept for each locale, and allocate little.
- **The same answers as i18n**, checked with i18n's own tests for everything that's kept.
- **The open fixes of i18n**, reviewed and taken with their tests and their authors' names.
- **One simple rule for the locale:** a fiber keeps the locale it was given, and nothing else.
- **Less code:** the gettext, key-value, cascade and similar backends of i18n aren't included.
  Backends of your own, and gems that bring one (gettext_i18n_rails), are meant to keep working.
- **Tested on** CRuby, JRuby and [RuBEAM](https://github.com/sampokuokkanen/RuBEAM).

## How it will be used

Rails depends on a gem called `i18n`. Bundler 4.1 can put another in its place, for each gem that asks for it:

```ruby
gem "slim-i18n"
override "i18n", with: "slim-i18n", in: "activesupport"
```

## Licence

MIT. The parts and tests taken from i18n are the Ruby I18n team's, under the same licence.
