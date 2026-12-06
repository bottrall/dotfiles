# frozen_string_literal: true

# Claude usage menu. Header: the fuller window as the title ("41% of weekly
# limit"), cache age as the caption (ember after a failed refresh). Body: a
# meter per window with the reset as clock time and countdown, and a pace
# tick marking how much of the window has elapsed: fill short of the tick is
# under pace, fill past it is ahead. When ahead, a yellow line says when the
# limit arrives at this rate, if that's before the reset.
#
# Numbers come from the cache the bar module writes, so opening never waits
# on the network. Each open also runs the bar module, which refreshes the
# cache only when it's past its TTL; the menu re-reads it when that's done.

require "date"
require "rbconfig"
require_relative "../scripts/claude_usage_lib"

module ClaudeMenu
  module_function

  BAR_SCRIPT = File.expand_path("../scripts/claude_usage.rb", __dir__)
  USAGE_URL = "https://claude.ai/settings/usage"
  WIDTH = 360
  METER_WIDTH = WIDTH - 2 - 40 # less the 1px window edges and 20px side padding
  LINK_GLYPH = "\u{F03CC}"

  # ---- pure: text for the widgets --------------------------------------

  # Resets arrive a second before the minute (06:09:59); show the minute.
  def clock(time, now)
    local = Time.at(((time.to_i + 30) / 60) * 60).localtime
    local.to_date == now.localtime.to_date ? local.strftime("%H:%M") : local.strftime("%a %H:%M")
  end

  def header_text(raw, now)
    windows = raw && ClaudeUsage.windows_from_cache(raw)
    return ["No usage yet", ClaudeUsage.failure(raw || {}) || "Loading…"] unless windows&.any?

    top = ClaudeUsage.fullest(windows)
    ["#{top[:used].round}% of #{top[:label].downcase} limit", age_text(raw, now)]
  end

  def age_text(raw, now)
    age = now.to_i - raw.fetch("fetched_at", now.to_i)
    ago = age < 60 ? "just now" : "#{ClaudeUsage.relative_time(age)} ago"
    error = ClaudeUsage.failure(raw)
    error ? "Couldn't refresh (#{error}) · numbers from #{ago}" : "Updated #{ago}"
  end

  # Everything a meter shows, as plain values.
  def meter_view(window, now)
    pace = ClaudeUsage.pace(window, now)
    used = window[:used]
    resets_at = window[:resets_at]
    {
      label: window[:label],
      value: "#{used.round}%",
      fraction: used / 100.0,
      level: ClaudeUsage.level(used),
      tick: pace&.fetch(:elapsed),
      reset: resets_at ? "Resets #{clock(resets_at, now)} · in #{ClaudeUsage.relative_time(resets_at - now)}" : "Idle",
      pace: pace_text(pace),
      note: note_text(used, pace, now),
    }
  end

  def pace_text(pace)
    return "" unless pace

    pace[:ahead] ? "Ahead of pace" : "Under pace"
  end

  # [text, :warning | :critical] or nil.
  def note_text(used, pace, now)
    return ["Limit reached", :critical] if used >= 100
    return nil unless pace&.fetch(:limit_at)

    ["At this pace you reach the limit #{clock(pace[:limit_at], now)}", :warning]
  end

  # ---- UI --------------------------------------------------------------

  def set_level(widget, level)
    %w[warning critical].each { widget.remove_css_class(it) }
    widget.add_css_class(level.to_s) unless level == :ok
  end

  # A meter's widgets and a lambda to fill them from a meter_view.
  def meter
    name = MenuUI.label("", "meter-label").tap { it.hexpand = true }
    value = MenuUI.label("", "meter-value")
    bar = Gtk::ProgressBar.new.tap do |progress|
      progress.add_css_class("meter")
      progress.hexpand = true
      progress.valign = :center
    end
    tick = Gtk::Box.new(:vertical, 0).tap do |box|
      box.add_css_class("pace-tick")
      box.halign = :start
    end
    track = Gtk::Overlay.new.tap do |overlay|
      overlay.add_css_class("meter-track")
      overlay.child = MenuUI.hbox(bar)
      overlay.add_overlay(tick)
    end
    reset = MenuUI.label("", "caption").tap { it.hexpand = true }
    pace = MenuUI.label("", "caption")
    note = MenuUI.label("", "meter-note")
    widget = MenuUI.vbox(MenuUI.hbox(name, value, css: "meter-top"), track,
                         MenuUI.hbox(reset, pace, css: "meter-foot"), note, css: "meter")

    fill = lambda do |view|
      name.text = view[:label]
      value.text = view[:value]
      bar.fraction = view[:fraction].clamp(0.0, 1.0)
      set_level(bar, view[:level])
      tick.visible = !view[:tick].nil?
      tick.margin_start = ((view[:tick] || 0) * METER_WIDTH).round.clamp(0, METER_WIDTH - 1)
      reset.text = view[:reset]
      pace.text = view[:pace]
      note.visible = !view[:note].nil?
      text, level = view[:note]
      note.text = text.to_s
      set_level(note, level || :ok)
    end
    [widget, fill]
  end

  def build(app, offset:, close:, **)
    MenuUI.dropdown(app, width: WIDTH, offset:).tap do |window|
      alive = true
      window.signal_connect("destroy") { alive = false }

      header, (_overline, title, caption) = MenuUI.header("Claude Code", "", "")
      meters = MenuUI.vbox(css: "meters")
      fills = []

      link = MenuUI.list do
        close.call
        MenuUI.spawn("xdg-open", USAGE_URL)
      end
      link.append(MenuUI.row(LINK_GLYPH, "Usage on claude.ai"))

      render = lambda do
        now = Time.now
        raw = ClaudeUsage.read_cache_file
        title.text, caption.text = header_text(raw, now)
        raw && ClaudeUsage.failure(raw) ? caption.add_css_class("error") : caption.remove_css_class("error")
        windows = (raw && ClaudeUsage.windows_from_cache(raw)) || []
        while fills.size < windows.size
          widget, fill = meter
          meters.append(widget)
          fills << fill
        end
        windows.zip(fills).each { |w, fill| fill.call(meter_view(w, now)) }
      end

      window.child = MenuUI.vbox(header, meters, MenuUI.separator, link)
      render.call
      MenuUI.run([RbConfig.ruby, BAR_SCRIPT]) { render.call if alive }
      # Countdowns and the cache age move while it's open.
      GLib::Timeout.add_seconds(30) do
        render.call if alive
        alive
      end
    end
  end
end
