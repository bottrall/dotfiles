# frozen_string_literal: true

require 'date'

module Dotfiles::Menus::Claude
  Meter = Data.define(
    :label, #: String
    :value, #: String
    :fraction, #: Float
    :level, #: Symbol
    :tick, #: Float?
    :reset, #: String
    :pace, #: String
    :note #: [String, Symbol]?
  )

  extend self

  # @rbs time: Time
  # @rbs now: Time
  # @rbs return: String
  def clock(time, now)
    minute = Time.at(((time.to_i + 30) / 60) * 60).localtime
    minute.to_date == now.localtime.to_date ? minute.strftime('%H:%M') : minute.strftime('%a %H:%M')
  end

  # @rbs raw: Hash[String, untyped]
  # @rbs now: Time
  # @rbs return: [String, String]
  def header_text(raw, now)
    windows = Dotfiles::ClaudeUsage.windows_from_cache(raw) || []
    top = Dotfiles::ClaudeUsage.fullest(windows)
    return ['No usage yet', Dotfiles::ClaudeUsage.failure(raw) || 'Loading…'] unless top

    ["#{top.used.round}% of #{top.label.downcase} limit", age_text(raw, now)]
  end

  # @rbs raw: Hash[String, untyped]
  # @rbs now: Time
  # @rbs return: String
  def age_text(raw, now)
    age = now.to_i - raw.fetch('fetched_at', now.to_i)
    ago = age < 60 ? 'just now' : "#{Dotfiles::ClaudeUsage.relative_time(age)} ago"
    error = Dotfiles::ClaudeUsage.failure(raw)
    error ? "Couldn't refresh (#{error}) · numbers from #{ago}" : "Updated #{ago}"
  end

  # @rbs window: Dotfiles::ClaudeUsage::Window
  # @rbs now: Time
  # @rbs return: Meter
  def meter(window, now)
    pace = Dotfiles::ClaudeUsage.pace(window, now)
    used = window.used
    Meter.new(
      label: window.label,
      value: "#{used.round}%",
      fraction: used / 100.0,
      level: Dotfiles::ClaudeUsage.level(used),
      tick: pace&.elapsed,
      reset: reset_text(window.resets_at, now),
      pace: pace_text(pace),
      note: note(used, pace, now)
    )
  end

  # @rbs resets_at: Time?
  # @rbs now: Time
  # @rbs return: String
  def reset_text(resets_at, now)
    return 'Idle' unless resets_at

    "Resets #{clock(resets_at, now)} · in #{Dotfiles::ClaudeUsage.relative_time(resets_at - now)}"
  end

  # @rbs pace: Dotfiles::ClaudeUsage::Pace?
  # @rbs return: String
  def pace_text(pace)
    return '' unless pace

    pace.ahead ? 'Ahead of pace' : 'Under pace'
  end

  # @rbs used: Float
  # @rbs pace: Dotfiles::ClaudeUsage::Pace?
  # @rbs now: Time
  # @rbs return: [String, Symbol]?
  def note(used, pace, now)
    return ['Limit reached', :critical] if used >= 100

    limit_at = pace&.limit_at
    return nil unless limit_at

    ["At this pace you reach the limit #{clock(limit_at, now)}", :warning]
  end
end
