#!/usr/bin/env ruby
# frozen_string_literal: true

require File.expand_path('../../../boot', File.realpath(__dir__))
require 'json'
require 'net/http'

puts JSON.generate(
  Dotfiles::ClaudeUsage::Bar.payload(
    now: Time.now,
    cache_path: Dotfiles::ClaudeUsage::Cache.path(Dir.home),
    credentials_path: File.join(Dir.home, '.claude', '.credentials.json'),
    http: Net::HTTP
  )
)
