require "bundler/gem_tasks"
require "rake/testtask"

task default: :test

Rake::TestTask.new(:test) do |t|
  t.libs << "lib" << "test"
  t.test_files = FileList["test/**/*_test.rb"].exclude("test/rails/**")
end

# With Action View: BUNDLE_GEMFILE=gemfiles/rails.gemfile bundle exec rake test:rails
Rake::TestTask.new("test:rails") do |t|
  t.libs << "lib" << "test"
  t.pattern = "test/rails/**/*_test.rb"
end
