# frozen_string_literal: true

require 'test_helper'
require 'tmpdir'
require 'support/fake_http'

describe Dotfiles::ClaudeUsage::Bar do
  let(:now) { Time.at(1_000_000) }
  let(:usage) { '{"five_hour":{"utilization":41.6,"resets_at":null},"seven_day":{"utilization":3,"resets_at":null}}' }

  def credentials(dir, expires_at: (now.to_i + 60) * 1000, token: 'tok')
    File.join(dir, 'credentials.json').tap do |path|
      File.write(path, JSON.generate('claudeAiOauth' => { 'accessToken' => token, 'expiresAt' => expires_at }))
    end
  end

  def cache(dir, raw)
    File.join(dir, 'cache.json').tap { |path| File.write(path, JSON.generate(raw)) }
  end

  def cached_windows(fetched_at)
    { 'fetched_at' => fetched_at,
      'windows' => [{ 'label' => '5-hour', 'short' => '5h', 'used' => 90, 'resets_at' => nil }] }
  end

  describe '.payload' do
    it 'serves a fresh cache without asking the API' do
      Dir.mktmpdir do |dir|
        http = FakeHttp.answering('200', usage)
        Dotfiles::ClaudeUsage::Bar.payload(
          now:, cache_path: cache(dir, cached_windows(now.to_i - 10)), credentials_path: credentials(dir), http:
        )

        assert_empty http.requests
      end
    end

    it 'shows the cached windows when the cache is fresh' do
      Dir.mktmpdir do |dir|
        payload = Dotfiles::ClaudeUsage::Bar.payload(
          now:,
          cache_path: cache(dir, cached_windows(now.to_i - 10)),
          credentials_path: credentials(dir),
          http: FakeHttp.answering('200', usage)
        )

        assert_equal({ text: '5h 90%', class: 'claude-usage-warning' }, payload)
      end
    end

    it 'records a failure in the cache' do
      Dir.mktmpdir do |dir|
        path = cache(dir, cached_windows(now.to_i - 1_000))
        Dotfiles::ClaudeUsage::Bar.payload(
          now:, cache_path: path, credentials_path: credentials(dir), http: FakeHttp.answering('429', '')
        )

        assert_equal ['HTTP 429', now.to_i], JSON.parse(File.read(path)).values_at('error', 'failed_at')
      end
    end

    it 'falls back to stale cached windows when the fetch fails' do
      Dir.mktmpdir do |dir|
        payload = Dotfiles::ClaudeUsage::Bar.payload(
          now:,
          cache_path: cache(dir, cached_windows(now.to_i - 1_000)),
          credentials_path: credentials(dir),
          http: FakeHttp.answering('429', '')
        )

        assert_equal '5h 90%', payload[:text]
      end
    end

    it 'shows n/a when the fetch fails and nothing is cached' do
      Dir.mktmpdir do |dir|
        payload = Dotfiles::ClaudeUsage::Bar.payload(
          now:,
          cache_path: File.join(dir, 'none.json'),
          credentials_path: credentials(dir),
          http: FakeHttp.answering('500', '')
        )

        assert_equal({ text: 'n/a', class: 'claude-usage-error' }, payload)
      end
    end

    it 'caches what it fetched' do
      Dir.mktmpdir do |dir|
        path = File.join(dir, 'cache.json')
        Dotfiles::ClaudeUsage::Bar.payload(
          now:, cache_path: path, credentials_path: credentials(dir), http: FakeHttp.answering('200', usage)
        )

        assert_equal now.to_i, JSON.parse(File.read(path)).fetch('fetched_at')
      end
    end

    it 'shows what it fetched' do
      Dir.mktmpdir do |dir|
        payload = Dotfiles::ClaudeUsage::Bar.payload(
          now:,
          cache_path: File.join(dir, 'cache.json'),
          credentials_path: credentials(dir),
          http: FakeHttp.answering('200', usage)
        )

        assert_equal({ text: '5h 42% · 7d 3%', class: 'claude-usage' }, payload)
      end
    end
  end

  describe '.token' do
    it 'fails for an expired token' do
      Dir.mktmpdir do |dir|
        result = Dotfiles::ClaudeUsage::Bar.token(credentials(dir, expires_at: now.to_i * 1000), now)

        assert_equal 'token expired', result.message
      end
    end

    it 'gives the access token while it is valid' do
      Dir.mktmpdir { |dir| assert_equal 'tok', Dotfiles::ClaudeUsage::Bar.token(credentials(dir), now) }
    end

    it 'fails for missing credentials' do
      Dir.mktmpdir do |dir|
        result = Dotfiles::ClaudeUsage::Bar.token(File.join(dir, 'none.json'), now)

        assert_equal 'credentials not found or invalid', result.message
      end
    end
  end

  describe '.fetch' do
    it 'passes a token failure through without a request' do
      failure = Dotfiles::ClaudeUsage::Failure.new(message: 'token expired')

      assert_same failure, Dotfiles::ClaudeUsage::Bar.fetch(failure, FakeHttp.answering('200', usage))
    end

    it 'fails with the status of an unsuccessful response' do
      assert_equal 'HTTP 503', Dotfiles::ClaudeUsage::Bar.fetch('tok', FakeHttp.answering('503', '')).message
    end

    it 'sends the token as a bearer credential' do
      http = FakeHttp.answering('200', usage)
      Dotfiles::ClaudeUsage::Bar.fetch('tok', http)

      assert_equal 'Bearer tok', http.requests.first.last.fetch('Authorization')
    end

    it 'parses the windows of a successful response' do
      assert_equal %w[5h 7d], Dotfiles::ClaudeUsage::Bar.fetch('tok', FakeHttp.answering('200', usage)).map(&:short)
    end

    it 'fails as a network error when the request raises' do
      result = Dotfiles::ClaudeUsage::Bar.fetch('tok', FakeHttp.failing(SocketError.new('no route')))

      assert_equal 'network error', result.message
    end
  end
end
