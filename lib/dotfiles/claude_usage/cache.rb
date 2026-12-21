# frozen_string_literal: true

require 'json'

module Dotfiles::ClaudeUsage::Cache
  extend self

  # @rbs home: String
  # @rbs return: String
  def path(home) = File.join(home, '.cache', 'claude-usage.json')

  # @rbs path: String
  # @rbs return: Hash[String, untyped]?
  def read(path)
    raw = JSON.parse(File.read(path))
    raw.is_a?(Hash) ? raw : nil
  rescue Errno::ENOENT, JSON::ParserError
    nil
  end

  # @rbs path: String
  # @rbs raw: Hash[String, untyped]
  # @rbs return: void
  def write(path, raw)
    File.write(path, JSON.generate(raw))
  rescue Errno::ENOENT, IOError
    nil
  end
end
