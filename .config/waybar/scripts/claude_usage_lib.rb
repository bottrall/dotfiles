# frozen_string_literal: true

# Claude Code usage: the model shared by the bar module (claude_usage.rb) and
# the bar menu (menus/claude_menu.rb). Pure functions, plus reading the cache
# file the bar module writes. No network here: only the bar module fetches.
#
# Cache shape (~/.cache/claude-usage.json):
#   { "fetched_at": unix, "windows": [{ label, short, used, resets_at }],
#     "error": "HTTP 429", "failed_at": unix }   # error keys only after a failure

require 'json'
require 'time'

module ClaudeUsage
  module_function

  CACHE_PATH = File.expand_path('~/.cache/claude-usage.json')
  CACHE_TTL = 300 # seconds between real API hits
  WARNING_PCT = 80
  CRITICAL_PCT = 95
  # No projection this early in a window: a few minutes of use extrapolates
  # to nonsense.
  MIN_ELAPSED = 0.05
  WINDOWS = [
    { key: 'five_hour', label: '5-hour', short: '5h', length: 5 * 3_600 },
    { key: 'seven_day', label: 'Weekly', short: '7d', length: 7 * 86_400 },
  ].freeze

  FetchError = Class.new(StandardError)

  def clamp_pct(value) = value.clamp(0.0, 100.0)

  def relative_time(seconds)
    return 'now' if seconds <= 0

    days, rem = seconds.divmod(86_400)
    hours, rem = rem.divmod(3_600)
    mins, = rem.divmod(60)
    return "#{days.to_i}d #{hours.to_i}h" if days.positive?
    return "#{hours.to_i}h #{mins.to_i}m" if hours.positive?

    "#{mins.to_i}m"
  end

  def length_for(short) = WINDOWS.find { it[:short] == short }&.fetch(:length)

  # One window from the API response.
  def parse_window(entry, window)
    # resets_at is null while the window is idle (no active session)
    resets_at = entry.fetch('resets_at')&.then { Time.iso8601(it) }
    { label: window[:label], short: window[:short], length: window[:length],
      used: clamp_pct(Float(entry.fetch('utilization'))), resets_at: }
  rescue KeyError, TypeError, ArgumentError
    raise FetchError, 'unexpected response shape'
  end

  def parse_response(data)
    WINDOWS.filter_map { |window| parse_window(data[window[:key]], window) if data[window[:key]] }
  end

  # :ok, :warning or :critical for a percentage.
  def level(pct)
    return :critical if pct >= CRITICAL_PCT
    return :warning if pct >= WARNING_PCT

    :ok
  end

  def fullest(windows) = windows.max_by { it[:used] }

  def bar_text(windows) = windows.map { |w| "#{w[:short]} #{w[:used].round}%" }.join(' · ')

  def bar_class(windows)
    case level(fullest(windows)&.fetch(:used) || 0)
    when :critical then 'claude-usage-critical'
    when :warning then 'claude-usage-warning'
    else 'claude-usage'
    end
  end

  # How the window's spending compares with its clock. elapsed is the
  # fraction of the window gone; ahead means usage is outrunning it; limit_at
  # is when 100% arrives at the current rate, set only if that's before the
  # reset. nil for an idle window.
  def pace(window, now)
    resets_at = window[:resets_at]
    length = window[:length]
    return nil unless resets_at && length

    start = resets_at - length
    elapsed = ((now - start) / length).clamp(0.0, 1.0)
    used = window[:used]
    projected = start + ((now - start) * 100.0 / used) if used.positive? && elapsed >= MIN_ELAPSED
    { elapsed:, ahead: used / 100.0 > elapsed,
      limit_at: (projected if projected && used < 100 && projected < resets_at) }
  end

  def to_cache(windows, fetched_at:)
    { 'fetched_at' => fetched_at.to_i,
      'windows' => windows.map do |w|
        { 'label' => w[:label], 'short' => w[:short], 'used' => w[:used], 'resets_at' => w[:resets_at]&.iso8601 }
      end }
  end

  def windows_from_cache(raw)
    raw.fetch('windows').map do |w|
      { label: w.fetch('label'), short: w.fetch('short'), length: length_for(w.fetch('short')),
        used: w.fetch('used'), resets_at: w.fetch('resets_at')&.then { Time.iso8601(it) } }
    end
  rescue KeyError, TypeError, ArgumentError, NoMethodError
    nil
  end

  def fresh?(raw, now) = (now.to_i - raw.fetch('fetched_at', 0)) < CACHE_TTL

  # The last failure, if it's newer than the last success.
  def failure(raw)
    raw['error'] if raw['error'] && raw.fetch('failed_at', 0) >= raw.fetch('fetched_at', 0)
  end

  # The cache file as a Hash, whatever its age; nil if missing or unreadable.
  def read_cache_file(path = CACHE_PATH)
    raw = JSON.parse(File.read(path))
    raw.is_a?(Hash) ? raw : nil
  rescue Errno::ENOENT, JSON::ParserError
    nil
  end
end
