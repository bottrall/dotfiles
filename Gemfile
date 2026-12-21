# frozen_string_literal: true

source 'https://rubygems.org'

gem 'zeitwerk', '~> 2.8'

group :desktop, optional: true do
  gem 'gtk4', '~> 4.4'
end

group :development, :test do
  gem 'minitest', '~> 6.0', require: false
  gem 'prism', '~> 2.1', require: false
  gem 'rake', '~> 13.4', require: false
  gem 'simplecov', '~> 1.3', require: false

  gem 'rubocop-bottrall', '~> 0.4', '>= 0.4.1', require: false

  gem 'rbs', '~> 4.2', require: false
  gem 'rbs-inline', '~> 0.14', require: false
  gem 'steep', '~> 2.1', require: false

  gem 'guard', '~> 2.20', require: false
  gem 'guard-shell', '~> 0.7', require: false
end
