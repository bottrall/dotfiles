# frozen_string_literal: true

require 'fileutils'
require 'tmpdir'

desc 'Install the gem signatures rbs_collection.lock.yaml locks, writing the lockfile if there is none'
task :setup do
  sh 'rbs collection install'
end

def write_signatures(output)
  FileUtils.rm_rf(output)
  FileUtils.mkdir_p(output)
  sh 'rbs-inline', '--opt-out', "--output=#{output}", 'lib', verbose: false
end

desc 'Regenerate sig/generated from the inline annotations in lib/'
task :generate do
  write_signatures('sig/generated')
end

namespace :generate do
  desc 'Regenerate sig/generated whenever a file in lib/ changes'
  task :watch do
    require 'guard'
    require 'guard/commander'

    Guard.start(no_interactions: true)
  end
end

def signature_files(pattern)
  Dir[pattern].to_h { |path| [path, File.read(path)] }
end

namespace :rbs do
  desc 'Fail if sig/generated is out of date with lib/'
  task :check do
    FileUtils.mkdir_p(%w[tmp sig/generated])
    Dir.mktmpdir('rbs-check', 'tmp') do |dir|
      write_signatures(dir)
      sh 'diff', '-ru', 'sig/generated', dir do |ok, _|
        abort 'sig/generated is out of date; run bin/generate and commit the result' unless ok
      end
    end
  end

  desc 'Fail if rbs_collection.lock.yaml is out of date with rbs_collection.yaml or Gemfile.lock'
  task :collection_check do
    before = File.read('rbs_collection.lock.yaml')
    sh 'rbs collection update', verbose: false
    next if File.read('rbs_collection.lock.yaml') == before

    File.write('rbs_collection.lock.yaml', before)
    abort 'rbs_collection.lock.yaml is out of date; run `bundle exec rbs collection update` and commit the result'
  end

  desc 'Fail if a sig/manual file has no lib/ counterpart (a file or a Zeitwerk namespace directory)'
  task :lint_manual do
    stale = Dir['sig/manual/**/*.rbs'].reject do |file|
      lib_path = file.sub('sig/manual/', 'lib/').delete_suffix('.rbs')
      File.exist?("#{lib_path}.rb") || Dir.exist?(lib_path)
    end
    abort "sig/manual files without a lib/ counterpart: #{stale.join(', ')}" unless stale.empty?
  end

  desc 'Fail if a class sig/ declares `< Data` is declared again anywhere in sig/'
  task :lint_data do
    require_relative 'sig_check'

    offences = SigCheck.reopened_data_classes(signature_files('sig/**/*.rbs'))
    abort offences.join("\n") unless offences.empty?
  end

  desc 'Fail if sig/generated has a parameter `untyped` although its # @rbs tag gives it a type'
  task :lint_tags do
    require_relative 'sig_check'

    offences = SigCheck.untyped_tagged_parameters(signature_files('sig/generated/**/*.rbs'))
    abort offences.join("\n") unless offences.empty?
  end
end

namespace :steep do
  desc 'Type-check lib/ with Steep'
  task :check do
    sh "steep check --no-daemon #{ENV.fetch('STEEP_OPTS', '')}".strip
  end
end

desc 'Check the signatures and the RBS collection are current, lint the signatures, then type-check'
task typecheck: %w[rbs:check rbs:collection_check rbs:lint_manual rbs:lint_data rbs:lint_tags steep:check]
