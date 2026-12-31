require_relative "lib/i18n/version"

Gem::Specification.new do |s|
  s.name = "slim-i18n"
  s.version = I18n::SLIM_VERSION
  s.authors = ["Sampo Kuokkanen", "The Ruby I18n team"]
  s.homepage = "https://github.com/sampokuokkanen/slim-i18n"
  s.summary = "A smaller and faster i18n, with the same API for what applications use"
  s.license = "MIT"
  s.metadata = { "source_code_uri" => s.homepage, "rubygems_mfa_required" => "true" }
  s.files = Dir["lib/**/*.rb"] + %w[README.md LICENSE.txt]
  s.required_ruby_version = ">= 3.2"
end
