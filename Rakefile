# frozen_string_literal: true

require 'rake/testtask'
require 'rubocop/rake_task'

requested_tests = ENV.delete('TEST')&.split(',')
whole_suite = requested_tests.nil? && !ENV.key?('TESTOPTS')

Rake::TestTask.new(:test) do |t|
  t.libs << 'test' << 'lib'
  t.test_files = FileList[*(requested_tests || 'test/**/*_test.rb')]
  t.ruby_opts << '-rsupport/coverage' if whole_suite
  t.warning = false
end

RuboCop::RakeTask.new(:lint) do |t|
  t.options = ['--ignore-parent-exclusion', *ENV.fetch('RUBOCOP_OPTS', '').split]
end
