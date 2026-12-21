# frozen_string_literal: true

require 'json'
require 'net/http'

module Dotfiles::ClaudeUsage::Bar
  ENDPOINT = URI('https://api.anthropic.com/api/oauth/usage') #: URI::Generic
  HEADERS = {
    'Accept' => 'application/json',
    'Content-Type' => 'application/json',
    'User-Agent' => 'claude-usage-waybar/1.0',
    'anthropic-beta' => 'oauth-2025-04-20'
  }.freeze #: Hash[String, String]
  UNAVAILABLE = { text: 'n/a', class: 'claude-usage-error' }.freeze #: Hash[Symbol, String]

  extend self

  # @rbs now: Time
  # @rbs cache_path: String
  # @rbs credentials_path: String
  # @rbs http: singleton(Net::HTTP)
  # @rbs return: Hash[Symbol, String]
  def payload(now:, cache_path:, credentials_path:, http:)
    cached = Dotfiles::ClaudeUsage::Cache.read(cache_path) || {}
    cached_windows = Dotfiles::ClaudeUsage.windows_from_cache(cached)
    return show(cached_windows) if cached_windows && Dotfiles::ClaudeUsage.fresh?(cached, now)

    result = fetch(token(credentials_path, now), http)
    case result
    when Dotfiles::ClaudeUsage::Failure
      Dotfiles::ClaudeUsage::Cache.write(cache_path, cached.merge('error' => result.message, 'failed_at' => now.to_i))
      cached_windows ? show(cached_windows) : UNAVAILABLE
    else
      Dotfiles::ClaudeUsage::Cache.write(cache_path, Dotfiles::ClaudeUsage.to_cache(result, fetched_at: now))
      show(result)
    end
  end

  # @rbs credentials_path: String
  # @rbs now: Time
  # @rbs return: String | Dotfiles::ClaudeUsage::Failure
  def token(credentials_path, now)
    oauth = JSON.parse(File.read(credentials_path)).fetch('claudeAiOauth')
    if now >= Time.at(Float(oauth.fetch('expiresAt')) / 1000)
      return Dotfiles::ClaudeUsage::Failure.new(message: 'token expired')
    end

    oauth.fetch('accessToken')
  rescue Errno::ENOENT, JSON::ParserError, KeyError, TypeError, ArgumentError
    Dotfiles::ClaudeUsage::Failure.new(message: 'credentials not found or invalid')
  end

  # @rbs token: String | Dotfiles::ClaudeUsage::Failure
  # @rbs http: singleton(Net::HTTP)
  # @rbs return: Array[Dotfiles::ClaudeUsage::Window] | Dotfiles::ClaudeUsage::Failure
  def fetch(token, http)
    return token if token.is_a?(Dotfiles::ClaudeUsage::Failure)

    response = http.get_response(ENDPOINT, HEADERS.merge('Authorization' => "Bearer #{token}"))
    return Dotfiles::ClaudeUsage::Failure.new(message: "HTTP #{response.code}") unless response.code.start_with?('2')

    Dotfiles::ClaudeUsage.parse_response(JSON.parse(response.body.to_s))
  rescue JSON::ParserError, Net::ReadTimeout, SocketError, Errno::ECONNREFUSED, OpenSSL::SSL::SSLError
    Dotfiles::ClaudeUsage::Failure.new(message: 'network error')
  end

  private

  # @rbs windows: Array[Dotfiles::ClaudeUsage::Window]
  # @rbs return: Hash[Symbol, String]
  def show(windows) = { text: Dotfiles::ClaudeUsage.bar_text(windows), class: Dotfiles::ClaudeUsage.bar_class(windows) }
end
