# frozen_string_literal: true

require 'rbconfig'

module ClaudeMenu
  extend self

  BAR_SCRIPT = File.expand_path('../scripts/claude_usage.rb', __dir__)
  USAGE_URL = 'https://claude.ai/settings/usage'
  WIDTH = 360
  METER_WIDTH = WIDTH - 2 - 40
  LINK_GLYPH = "\u{F03CC}"

  def set_level(widget, level)
    %w[warning critical].each { widget.remove_css_class(it) }
    widget.add_css_class(level.to_s) unless level == :ok
  end

  def meter
    name = MenuUI.label('', 'meter-label').tap { it.hexpand = true }
    value = MenuUI.label('', 'meter-value')
    bar = Gtk::ProgressBar.new.tap do |progress|
      progress.add_css_class('meter')
      progress.hexpand = true
      progress.valign = :center
    end
    tick = Gtk::Box.new(:vertical, 0).tap do |box|
      box.add_css_class('pace-tick')
      box.halign = :start
    end
    track = Gtk::Overlay.new.tap do |overlay|
      overlay.add_css_class('meter-track')
      overlay.child = MenuUI.hbox(bar)
      overlay.add_overlay(tick)
    end
    reset = MenuUI.label('', 'caption').tap { it.hexpand = true }
    pace = MenuUI.label('', 'caption')
    note = MenuUI.label('', 'meter-note')
    widget = MenuUI.vbox(
      MenuUI.hbox(name, value, css: 'meter-top'),
      track,
      MenuUI.hbox(reset, pace, css: 'meter-foot'),
      note,
      css: 'meter'
    )

    fill = lambda do |view|
      name.text = view.label
      value.text = view.value
      bar.fraction = view.fraction.clamp(0.0, 1.0)
      set_level(bar, view.level)
      tick.visible = !view.tick.nil?
      tick.margin_start = ((view.tick || 0) * METER_WIDTH).round.clamp(0, METER_WIDTH - 1)
      reset.text = view.reset
      pace.text = view.pace
      note.visible = !view.note.nil?
      text, level = view.note
      note.text = text.to_s
      set_level(note, level || :ok)
    end
    [widget, fill]
  end

  def build(app, offset:, close:, **)
    MenuUI.dropdown(app, width: WIDTH, offset:).tap do |window|
      alive = true
      window.signal_connect('destroy') { alive = false }

      header, (_overline, title, caption) = MenuUI.header('Claude Code', '', '')
      meters = MenuUI.vbox(css: 'meters')
      fills = []

      link = MenuUI.list do
        close.call
        MenuUI.spawn('xdg-open', USAGE_URL)
      end
      link.append(MenuUI.row(LINK_GLYPH, 'Usage on claude.ai'))

      render = lambda do
        now = Time.now
        raw = Dotfiles::ClaudeUsage::Cache.read(Dotfiles::ClaudeUsage::Cache.path(Dir.home)) || {}
        title.text, caption.text = Dotfiles::Menus::Claude.header_text(raw, now)
        Dotfiles::ClaudeUsage.failure(raw) ? caption.add_css_class('error') : caption.remove_css_class('error')
        windows = Dotfiles::ClaudeUsage.windows_from_cache(raw) || []
        while fills.size < windows.size
          widget, fill = meter
          meters.append(widget)
          fills << fill
        end
        windows.zip(fills).each { |usage, fill| fill.call(Dotfiles::Menus::Claude.meter(usage, now)) }
      end

      window.child = MenuUI.vbox(header, meters, MenuUI.separator, link)
      render.call
      MenuUI.run([RbConfig.ruby, BAR_SCRIPT]) { render.call if alive }
      GLib::Timeout.add_seconds(30) do
        render.call if alive
        alive
      end
    end
  end
end
