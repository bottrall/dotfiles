# frozen_string_literal: true

require 'time'

module Dotfiles::ClaudeUsage
  CACHE_TTL = 300 #: Integer
  WARNING_PCT = 80 #: Integer
  CRITICAL_PCT = 95 #: Integer
  MIN_ELAPSED_TO_PROJECT = 0.05 #: Float

  Span = Data.define(
    :key, #: String
    :label, #: String
    :short, #: String
    :length #: Integer
  )

  Window = Data.define(
    :label, #: String
    :short, #: String
    :length, #: Integer?
    :used, #: Float
    :resets_at #: Time?
  )

  Pace = Data.define(
    :elapsed, #: Float
    :ahead, #: bool
    :limit_at #: Time?
  )

  Failure = Data.define(
    :message #: String
  )

  SPANS = [
    Span.new(key: 'five_hour', label: '5-hour', short: '5h', length: 5 * 3_600),
    Span.new(key: 'seven_day', label: 'Weekly', short: '7d', length: 7 * 86_400)
  ].freeze #: Array[Span]

  extend self

  # @rbs seconds: Integer | Float
  # @rbs return: String
  def relative_time(seconds)
    return 'now' if seconds <= 0

    days, rem = seconds.divmod(86_400)
    hours, rem = rem.divmod(3_600)
    mins, = rem.divmod(60)
    return "#{days.to_i}d #{hours.to_i}h" if days.positive?
    return "#{hours.to_i}h #{mins.to_i}m" if hours.positive?

    "#{mins.to_i}m"
  end

  # @rbs data: Hash[String, untyped]
  # @rbs return: Array[Window] | Failure
  def parse_response(data)
    entries = SPANS.filter_map { |span| [span, data[span.key]] if data[span.key] }
    windows = entries.filter_map { |span, entry| parse_window(entry, span) }
    windows.size == entries.size ? windows : Failure.new(message: 'unexpected response shape')
  end

  # @rbs pct: Numeric
  # @rbs return: Symbol
  def level(pct)
    return :critical if pct >= CRITICAL_PCT
    return :warning if pct >= WARNING_PCT

    :ok
  end

  # @rbs windows: Array[Window]
  # @rbs return: Window?
  def fullest(windows) = windows.max_by(&:used)

  # @rbs windows: Array[Window]
  # @rbs return: String
  def bar_text(windows) = windows.map { |window| "#{window.short} #{window.used.round}%" }.join(' · ')

  # @rbs windows: Array[Window]
  # @rbs return: String
  def bar_class(windows)
    case level(windows.map(&:used).max || 0)
    when :critical then 'claude-usage-critical'
    when :warning then 'claude-usage-warning'
    else 'claude-usage'
    end
  end

  # @rbs window: Window
  # @rbs now: Time
  # @rbs return: Pace?
  def pace(window, now)
    resets_at = window.resets_at
    length = window.length
    return nil unless resets_at && length

    start = resets_at - length
    elapsed = ((now - start) / length).clamp(0.0, 1.0)
    used = window.used
    projected = start + ((now - start) * 100.0 / used) if used.positive? && elapsed >= MIN_ELAPSED_TO_PROJECT
    limit_at = projected if projected && used < 100 && projected < resets_at
    Pace.new(elapsed:, ahead: used / 100.0 > elapsed, limit_at:)
  end

  # @rbs windows: Array[Window]
  # @rbs fetched_at: Time
  # @rbs return: Hash[String, untyped]
  def to_cache(windows, fetched_at:)
    {
      'fetched_at' => fetched_at.to_i,
      'windows' => windows.map do |window|
        {
          'label' => window.label,
          'short' => window.short,
          'used' => window.used,
          'resets_at' => window.resets_at&.iso8601
        }
      end
    }
  end

  # @rbs raw: Hash[String, untyped]
  # @rbs return: Array[Window]?
  def windows_from_cache(raw)
    raw.fetch('windows').map do |entry|
      Window.new(
        label: entry.fetch('label'),
        short: entry.fetch('short'),
        length: SPANS.find { |span| span.short == entry.fetch('short') }&.length,
        used: Float(entry.fetch('used')),
        resets_at: entry.fetch('resets_at')&.then { Time.iso8601(it) }
      )
    end
  rescue KeyError, TypeError, ArgumentError, NoMethodError
    nil
  end

  # @rbs raw: Hash[String, untyped]
  # @rbs now: Time
  # @rbs return: bool
  def fresh?(raw, now) = (now.to_i - raw.fetch('fetched_at', 0)) < CACHE_TTL

  # @rbs raw: Hash[String, untyped]
  # @rbs return: String?
  def failure(raw)
    raw['error'] if raw['error'] && raw.fetch('failed_at', 0) >= raw.fetch('fetched_at', 0)
  end

  private

  # @rbs entry: Hash[String, untyped]
  # @rbs span: Span
  # @rbs return: Window?
  def parse_window(entry, span)
    Window.new(
      label: span.label,
      short: span.short,
      length: span.length,
      used: Float(entry.fetch('utilization')).clamp(0.0, 100.0),
      resets_at: entry.fetch('resets_at')&.then { Time.iso8601(it) }
    )
  rescue KeyError, TypeError, ArgumentError
    nil
  end
end
