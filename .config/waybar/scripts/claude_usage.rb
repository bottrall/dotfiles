#!/usr/bin/env ruby
# frozen_string_literal: true

# Waybar module: Claude Code 5-hour and weekly usage limits.
#
# Reads the OAuth token Claude Code stores at ~/.claude/.credentials.json and
# queries Anthropic's official usage endpoint, so the numbers match what
# `/usage` shows in-app and cover account-wide activity across machines.
# Prints one line of JSON for a waybar custom module (return-type: "json").
#
# Display follows the hotglass contract (hotglass/DESIGN.md): healthy state is
# neutral, so the bar shows "5h N% · 7d N%" in plain text. There's no
# tooltip: a click opens the usage menu (menus/claude_menu.rb), which reads
# the cache this script writes. Color means attention: the class turns
# claude-usage-warning and claude-usage-critical at the thresholds in
# claude_usage_lib.rb on the fuller window, and claude-usage-error when
# nothing could be loaded.
#
# Rate limiting: the API is hit at most once per CACHE_TTL, no matter how
# often waybar (or the menu) runs this, and the last good response is kept in
# ~/.cache and served if the endpoint errors or rate-limits. A failure is
# recorded in the cache next to the numbers so the menu can say so.

require 'json'
require 'net/http'
require_relative 'claude_usage_lib'

CREDENTIALS_PATH = File.expand_path('~/.claude/.credentials.json')
ENDPOINT = URI('https://api.anthropic.com/api/oauth/usage')
USER_AGENT = 'claude-usage-waybar/1.0'

FetchError = ClaudeUsage::FetchError

# --- effects: credentials, network, cache --------------------------------------

def read_token
  oauth = JSON.parse(File.read(CREDENTIALS_PATH)).fetch('claudeAiOauth', {})
  token = oauth.fetch('accessToken')
  raise FetchError, 'token expired' if Time.now >= Time.at(Float(oauth.fetch('expiresAt')) / 1000)

  token
rescue Errno::ENOENT, JSON::ParserError, KeyError, TypeError, ArgumentError
  raise FetchError, 'credentials not found or invalid'
end

def fetch_windows(token)
  response = Net::HTTP.get_response(
    ENDPOINT,
    {
      'Authorization' => "Bearer #{token}",
      'Accept' => 'application/json',
      'Content-Type' => 'application/json',
      'User-Agent' => USER_AGENT,
      'anthropic-beta' => 'oauth-2025-04-20',
    },
  )
  raise FetchError, "HTTP #{response.code}" unless response.is_a?(Net::HTTPSuccess)

  ClaudeUsage.parse_response(JSON.parse(response.body))
rescue JSON::ParserError, Net::ReadTimeout, SocketError, Errno::ECONNREFUSED, OpenSSL::SSL::SSLError
  raise FetchError, 'network error'
end

def write_cache(raw)
  File.write(ClaudeUsage::CACHE_PATH, JSON.generate(raw))
rescue Errno::ENOENT, IOError
  nil # a failed cache write just costs us the next cache hit
end

# --- entry point ---------------------------------------------------------------

def payload_from(windows)
  { text: ClaudeUsage.bar_text(windows), class: ClaudeUsage.bar_class(windows) }
end

def usage_payload(now = Time.now)
  cached = ClaudeUsage.read_cache_file
  cached_windows = cached && ClaudeUsage.windows_from_cache(cached)
  return payload_from(cached_windows) if cached_windows && ClaudeUsage.fresh?(cached, now)

  windows = fetch_windows(read_token)
  write_cache(ClaudeUsage.to_cache(windows, fetched_at: now))
  payload_from(windows)
rescue FetchError => e
  write_cache((cached || {}).merge('error' => e.message, 'failed_at' => now.to_i))
  return payload_from(cached_windows) if cached_windows

  { text: 'n/a', class: 'claude-usage-error' }
end

puts JSON.generate(usage_payload)
