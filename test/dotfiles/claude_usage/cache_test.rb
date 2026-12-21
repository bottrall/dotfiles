# frozen_string_literal: true

require 'test_helper'
require 'tmpdir'

describe Dotfiles::ClaudeUsage::Cache do
  def in_tmp(&) = Dir.mktmpdir('cache', &)

  describe '.path' do
    it 'lives in the home cache directory' do
      assert_equal '/home/me/.cache/claude-usage.json', Dotfiles::ClaudeUsage::Cache.path('/home/me')
    end
  end

  describe '.read' do
    it 'gives nothing for JSON that is not an object' do
      in_tmp do |dir|
        File.write(File.join(dir, 'c.json'), '[1]')

        assert_nil Dotfiles::ClaudeUsage::Cache.read(File.join(dir, 'c.json'))
      end
    end

    it 'gives the object the file holds' do
      in_tmp do |dir|
        File.write(File.join(dir, 'c.json'), '{"fetched_at":1}')

        assert_equal({ 'fetched_at' => 1 }, Dotfiles::ClaudeUsage::Cache.read(File.join(dir, 'c.json')))
      end
    end

    it 'gives nothing for a missing file' do
      in_tmp { |dir| assert_nil Dotfiles::ClaudeUsage::Cache.read(File.join(dir, 'none.json')) }
    end

    it 'gives nothing for a file that is not JSON' do
      in_tmp do |dir|
        File.write(File.join(dir, 'c.json'), 'not json')

        assert_nil Dotfiles::ClaudeUsage::Cache.read(File.join(dir, 'c.json'))
      end
    end
  end

  describe '.write' do
    it 'writes the object as JSON' do
      in_tmp do |dir|
        Dotfiles::ClaudeUsage::Cache.write(File.join(dir, 'c.json'), { 'fetched_at' => 1 })

        assert_equal '{"fetched_at":1}', File.read(File.join(dir, 'c.json'))
      end
    end

    it 'gives up quietly when the directory is missing' do
      in_tmp { |dir| assert_nil Dotfiles::ClaudeUsage::Cache.write(File.join(dir, 'gone', 'c.json'), {}) }
    end
  end
end
