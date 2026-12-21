# frozen_string_literal: true

require 'test_helper'

describe Dotfiles::ClaudeUsage do
  def window(used: 40.0, resets_at: Time.at(10_000), length: 5 * 3_600, short: '5h', label: '5-hour')
    Dotfiles::ClaudeUsage::Window.new(label:, short:, length:, used:, resets_at:)
  end

  describe '.relative_time' do
    it 'says now for a time already passed' do
      assert_equal 'now', Dotfiles::ClaudeUsage.relative_time(0)
    end

    it 'gives days and hours past a day' do
      assert_equal '2d 3h', Dotfiles::ClaudeUsage.relative_time((2 * 86_400) + (3 * 3_600) + 59)
    end

    it 'gives hours and minutes past an hour' do
      assert_equal '1h 5m', Dotfiles::ClaudeUsage.relative_time(3_600 + 300 + 7)
    end

    it 'gives minutes under an hour' do
      assert_equal '4m', Dotfiles::ClaudeUsage.relative_time(4.9 * 60)
    end
  end

  describe '.parse_response' do
    it 'fails when a window has the wrong shape' do
      result = Dotfiles::ClaudeUsage.parse_response({ 'five_hour' => { 'utilization' => 'lots' } })

      assert_equal Dotfiles::ClaudeUsage::Failure.new(message: 'unexpected response shape'), result
    end

    it 'reads each window the response has, clamping its use to 0..100' do
      data = {
        'five_hour' => { 'utilization' => 120, 'resets_at' => '2026-12-20T10:00:00Z' },
        'seven_day' => { 'utilization' => 3.5, 'resets_at' => nil }
      }
      expected = [
        Dotfiles::ClaudeUsage::Window.new(
          label: '5-hour', short: '5h', length: 18_000, used: 100.0, resets_at: Time.iso8601('2026-12-20T10:00:00Z')
        ),
        Dotfiles::ClaudeUsage::Window.new(label: 'Weekly', short: '7d', length: 604_800, used: 3.5, resets_at: nil)
      ]

      assert_equal expected, Dotfiles::ClaudeUsage.parse_response(data)
    end

    it 'skips windows the response leaves out' do
      assert_empty Dotfiles::ClaudeUsage.parse_response({ 'seven_day_opus' => nil })
    end
  end

  describe '.level' do
    it 'is critical from 95%' do
      assert_equal :critical, Dotfiles::ClaudeUsage.level(95)
    end

    it 'is a warning from 80%' do
      assert_equal :warning, Dotfiles::ClaudeUsage.level(80)
    end

    it 'is ok below 80%' do
      assert_equal :ok, Dotfiles::ClaudeUsage.level(79.9)
    end
  end

  describe '.fullest' do
    it 'picks the window with the most use' do
      assert_in_delta(90.0, Dotfiles::ClaudeUsage.fullest([window(used: 10.0), window(used: 90.0)]).used)
    end
  end

  describe '.bar_text' do
    it 'shows each window as short name and rounded percentage' do
      windows = [window(used: 41.6), window(short: '7d', used: 3.2)]

      assert_equal '5h 42% · 7d 3%', Dotfiles::ClaudeUsage.bar_text(windows)
    end
  end

  describe '.bar_class' do
    it 'turns critical on the fuller window' do
      assert_equal 'claude-usage-critical', Dotfiles::ClaudeUsage.bar_class([window(used: 10.0), window(used: 99.0)])
    end

    it 'turns to a warning on the fuller window' do
      assert_equal 'claude-usage-warning', Dotfiles::ClaudeUsage.bar_class([window(used: 85.0)])
    end

    it 'stays neutral with no windows' do
      assert_equal 'claude-usage', Dotfiles::ClaudeUsage.bar_class([])
    end
  end

  describe '.pace' do
    it 'has none for an idle window' do
      assert_nil Dotfiles::ClaudeUsage.pace(window(resets_at: nil), Time.at(0))
    end

    it 'has none for a window of unknown length' do
      assert_nil Dotfiles::ClaudeUsage.pace(window(length: nil), Time.at(0))
    end

    it 'gives how much of the window has elapsed' do
      pace = Dotfiles::ClaudeUsage.pace(window(resets_at: Time.at(1_000), length: 1_000), Time.at(250))

      assert_in_delta 0.25, pace.elapsed
    end

    it 'is ahead when use outruns the clock' do
      pace = Dotfiles::ClaudeUsage.pace(window(used: 50.0, resets_at: Time.at(1_000), length: 1_000), Time.at(250))

      assert pace.ahead
    end

    it 'is under pace when the clock outruns use' do
      pace = Dotfiles::ClaudeUsage.pace(window(used: 10.0, resets_at: Time.at(1_000), length: 1_000), Time.at(250))

      refute pace.ahead
    end

    it 'projects when the limit arrives if that is before the reset' do
      pace = Dotfiles::ClaudeUsage.pace(window(used: 50.0, resets_at: Time.at(1_000), length: 1_000), Time.at(250))

      assert_equal Time.at(500), pace.limit_at
    end

    it 'projects nothing when the limit would arrive after the reset' do
      pace = Dotfiles::ClaudeUsage.pace(window(used: 10.0, resets_at: Time.at(1_000), length: 1_000), Time.at(250))

      assert_nil pace.limit_at
    end

    it 'projects nothing once the limit is reached' do
      pace = Dotfiles::ClaudeUsage.pace(window(used: 100.0, resets_at: Time.at(1_000), length: 1_000), Time.at(250))

      assert_nil pace.limit_at
    end

    it 'projects nothing with no use yet' do
      pace = Dotfiles::ClaudeUsage.pace(window(used: 0.0, resets_at: Time.at(1_000), length: 1_000), Time.at(250))

      assert_nil pace.limit_at
    end

    it 'projects nothing this early in a window' do
      pace = Dotfiles::ClaudeUsage.pace(window(used: 4.0, resets_at: Time.at(1_000), length: 1_000), Time.at(40))

      assert_nil pace.limit_at
    end
  end

  describe '.to_cache' do
    it 'stores the fetch time and each window' do
      windows = [window(resets_at: Time.utc(2026, 12, 20, 10)), window(short: '7d', label: 'Weekly', resets_at: nil)]
      expected = {
        'fetched_at' => 100,
        'windows' => [
          { 'label' => '5-hour', 'short' => '5h', 'used' => 40.0, 'resets_at' => '2026-12-20T10:00:00Z' },
          { 'label' => 'Weekly', 'short' => '7d', 'used' => 40.0, 'resets_at' => nil }
        ]
      }

      assert_equal expected, Dotfiles::ClaudeUsage.to_cache(windows, fetched_at: Time.at(100))
    end
  end

  describe '.windows_from_cache' do
    it 'gives an idle window no reset' do
      raw = { 'windows' => [{ 'label' => '5-hour', 'short' => '5h', 'used' => 0, 'resets_at' => nil }] }

      assert_nil Dotfiles::ClaudeUsage.windows_from_cache(raw).first.resets_at
    end

    it 'gives a window it does not know no length' do
      raw = { 'windows' => [{ 'label' => 'Opus', 'short' => 'op', 'used' => 1, 'resets_at' => nil }] }

      assert_nil Dotfiles::ClaudeUsage.windows_from_cache(raw).first.length
    end

    it 'reads back what to_cache stored' do
      windows = [window(resets_at: Time.utc(2026, 12, 20, 10)), window(short: '7d', label: 'Weekly', length: 604_800)]
      raw = JSON.parse(JSON.generate(Dotfiles::ClaudeUsage.to_cache(windows, fetched_at: Time.at(0))))

      assert_equal windows, Dotfiles::ClaudeUsage.windows_from_cache(raw)
    end

    it 'gives nothing for a cache without windows' do
      assert_nil Dotfiles::ClaudeUsage.windows_from_cache({ 'error' => 'HTTP 429' })
    end
  end

  describe '.fresh?' do
    it 'is fresh within the TTL' do
      assert Dotfiles::ClaudeUsage.fresh?({ 'fetched_at' => 1_000 }, Time.at(1_299))
    end

    it 'is stale once the TTL has passed' do
      refute Dotfiles::ClaudeUsage.fresh?({ 'fetched_at' => 1_000 }, Time.at(1_300))
    end
  end

  describe '.failure' do
    it 'gives the error when it is newer than the last success' do
      assert_equal 'HTTP 429',
                   Dotfiles::ClaudeUsage.failure({ 'error' => 'HTTP 429', 'failed_at' => 5, 'fetched_at' => 4 })
    end

    it 'gives nothing when a success followed the error' do
      assert_nil Dotfiles::ClaudeUsage.failure({ 'error' => 'HTTP 429', 'failed_at' => 3, 'fetched_at' => 4 })
    end

    it 'gives nothing without an error' do
      assert_nil Dotfiles::ClaudeUsage.failure({ 'fetched_at' => 4 })
    end
  end
end
