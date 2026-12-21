# frozen_string_literal: true

require 'test_helper'

describe Dotfiles::Menus::Claude do
  let(:now) { Time.new(2026, 12, 20, 9, 0, 0) }

  def window(used: 40.0, resets_at: nil, length: 18_000)
    Dotfiles::ClaudeUsage::Window.new(label: '5-hour', short: '5h', length:, used:, resets_at:)
  end

  def raw(used: 41.6, fetched_at: now.to_i - 30, **extra)
    { 'fetched_at' => fetched_at,
      'windows' => [{ 'label' => 'Weekly', 'short' => '7d', 'used' => used, 'resets_at' => nil }] }
      .merge(extra)
  end

  describe '.clock' do
    it 'shows the minute a reset lands on, as resets arrive a second early' do
      assert_equal '10:00', Dotfiles::Menus::Claude.clock(Time.new(2026, 12, 20, 9, 59, 59), now)
    end

    it 'adds the weekday for another day' do
      assert_equal 'Mon 06:10', Dotfiles::Menus::Claude.clock(Time.new(2026, 12, 21, 6, 9, 59), now)
    end
  end

  describe '.header_text' do
    it 'says no usage yet, with the failure, when nothing is cached' do
      assert_equal ['No usage yet', 'HTTP 429'], Dotfiles::Menus::Claude.header_text({ 'error' => 'HTTP 429' }, now)
    end

    it 'says it is loading when nothing is cached and nothing failed' do
      assert_equal ['No usage yet', 'Loading…'], Dotfiles::Menus::Claude.header_text({}, now)
    end

    it 'titles the fuller window and captions the cache age' do
      assert_equal ['42% of weekly limit', 'Updated just now'], Dotfiles::Menus::Claude.header_text(raw, now)
    end
  end

  describe '.age_text' do
    it 'gives the age past a minute' do
      assert_equal 'Updated 5m ago', Dotfiles::Menus::Claude.age_text(raw(fetched_at: now.to_i - 300), now)
    end

    it 'says the refresh failed and how old the numbers are' do
      text = Dotfiles::Menus::Claude.age_text(raw('error' => 'HTTP 429', 'failed_at' => now.to_i), now)

      assert_equal "Couldn't refresh (HTTP 429) · numbers from just now", text
    end
  end

  describe '.meter' do
    it 'describes an idle window' do
      expected = Dotfiles::Menus::Claude::Meter.new(
        label: '5-hour', value: '40%', fraction: 0.4, level: :ok, tick: nil, reset: 'Idle', pace: '', note: nil
      )

      assert_equal expected, Dotfiles::Menus::Claude.meter(window, now)
    end

    it 'ticks how much of an active window has elapsed' do
      meter = Dotfiles::Menus::Claude.meter(window(resets_at: now + 9_000), now)

      assert_in_delta 0.5, meter.tick
    end
  end

  describe '.reset_text' do
    it 'says idle without a reset' do
      assert_equal 'Idle', Dotfiles::Menus::Claude.reset_text(nil, now)
    end

    it 'gives the reset as clock time and countdown' do
      assert_equal 'Resets 10:30 · in 1h 30m', Dotfiles::Menus::Claude.reset_text(now + 5_400, now)
    end
  end

  describe '.pace_text' do
    it 'is empty without a pace' do
      assert_equal '', Dotfiles::Menus::Claude.pace_text(nil)
    end

    it 'says ahead of pace' do
      pace = Dotfiles::ClaudeUsage::Pace.new(elapsed: 0.1, ahead: true, limit_at: nil)

      assert_equal 'Ahead of pace', Dotfiles::Menus::Claude.pace_text(pace)
    end

    it 'says under pace' do
      pace = Dotfiles::ClaudeUsage::Pace.new(elapsed: 0.9, ahead: false, limit_at: nil)

      assert_equal 'Under pace', Dotfiles::Menus::Claude.pace_text(pace)
    end
  end

  describe '.note' do
    it 'says the limit is reached at 100%' do
      assert_equal ['Limit reached', :critical], Dotfiles::Menus::Claude.note(100.0, nil, now)
    end

    it 'says nothing without a pace' do
      assert_nil Dotfiles::Menus::Claude.note(50.0, nil, now)
    end

    it 'says nothing when the limit comes after the reset' do
      pace = Dotfiles::ClaudeUsage::Pace.new(elapsed: 0.5, ahead: false, limit_at: nil)

      assert_nil Dotfiles::Menus::Claude.note(50.0, pace, now)
    end

    it 'warns when the limit arrives at this pace' do
      pace = Dotfiles::ClaudeUsage::Pace.new(elapsed: 0.5, ahead: true, limit_at: now + 3_600)

      assert_equal ['At this pace you reach the limit 10:00', :warning], Dotfiles::Menus::Claude.note(80.0, pace, now)
    end
  end
end
