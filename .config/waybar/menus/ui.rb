# frozen_string_literal: true

# Shared building blocks for the hotglass bar menus: layer-shell setup, the
# click catcher, and the header / row / button widgets every menu is made of.
# Styling lives in menus.css (generated from hotglass/templates/menus.css.erb).

require "yaml"

module LayerShell; end
GObjectIntrospection::Loader.new(LayerShell).load("Gtk4LayerShell")

module MenuUI
  module_function

  TOKENS_PATH = File.expand_path("~/.config/hotglass/tokens.yml")

  # Overlays sit overlay_offset from the bar and the screen edge (tokens.yml).
  def overlay_offset
    YAML.load_file(TOKENS_PATH).fetch("overlay_offset", 24)
  rescue Errno::ENOENT, Psych::SyntaxError
    24
  end

  def make_layer(window, namespace:, anchors:, keyboard:, margin: 0, exclusive: nil)
    return unless LayerShell.supported?

    LayerShell.init_for_window(window)
    LayerShell.set_namespace(window, namespace)
    LayerShell.set_layer(window, LayerShell::Layer::OVERLAY)
    anchors.each do |edge|
      LayerShell.set_anchor(window, edge, true)
      LayerShell.set_margin(window, edge, margin)
    end
    LayerShell.set_keyboard_mode(window, keyboard)
    LayerShell.set_exclusive_zone(window, exclusive) if exclusive
  end

  # Top-right under the bar; MenuHost then moves it under the pointer.
  # Layers respect waybar's exclusive zone, so the margin is measured from
  # the bar's bottom edge. Keyboard focus on demand:
  # it has focus when it opens, so Esc and arrow keys work at once.
  def dropdown(app, width:, offset:)
    Gtk::ApplicationWindow.new(app).tap do |window|
      window.decorated = false
      window.resizable = false
      window.add_css_class("hotglass-menu")
      window.set_default_size(width, -1)
      make_layer(window, namespace: "hotglass-menu",
                         anchors: [LayerShell::Edge::TOP, LayerShell::Edge::RIGHT],
                         keyboard: LayerShell::KeyboardMode::ON_DEMAND, margin: offset)
    end
  end

  # The left margin that centres a menu `width` wide under the pointer,
  # kept at least `edge` (overlay_offset) from both screen edges.
  def left_margin(pointer_x, monitor_width, width, edge)
    (pointer_x - (width / 2.0)).round.clamp(edge, [monitor_width - width - edge, edge].max)
  end

  # Move a dropdown from the top-right corner to `left` px from the left
  # edge, keeping its distance under the bar.
  def place_at(window, left)
    return unless LayerShell.supported?

    LayerShell.set_anchor(window, LayerShell::Edge::RIGHT, false)
    LayerShell.set_anchor(window, LayerShell::Edge::LEFT, true)
    LayerShell.set_margin(window, LayerShell::Edge::LEFT, left)
  end

  # An invisible full-screen layer (the bar included: exclusive zone -1)
  # beneath the open menu; any click on it closes the menu. Closing on focus
  # loss can't work with Hyprland's follow_mouse, which moves focus on hover.
  def catcher(app, &on_click)
    Gtk::ApplicationWindow.new(app).tap do |catcher|
      catcher.decorated = false
      catcher.add_css_class("hotglass-menu-catcher")
      edges = LayerShell::Edge
      make_layer(catcher, namespace: "hotglass-menu-catcher",
                          anchors: [edges::TOP, edges::BOTTOM, edges::LEFT, edges::RIGHT],
                          keyboard: LayerShell::KeyboardMode::NONE, exclusive: -1)
      # GTK won't map a window with no content.
      catcher.child = Gtk::Box.new(:vertical, 0).tap do |fill|
        fill.hexpand = true
        fill.vexpand = true
      end
      click = Gtk::GestureClick.new
      click.button = 0 # any button
      click.signal_connect("pressed") { on_click.call }
      catcher.add_controller(click)
    end
  end

  def on_escape(window, &block)
    keys = Gtk::EventControllerKey.new
    keys.signal_connect("key-pressed") do |_controller, keyval, _keycode, _state|
      next false unless keyval == Gdk::Keyval::KEY_Escape

      block.call
      true
    end
    window.add_controller(keys)
  end

  def label(text, *css_classes, xalign: 0.0)
    Gtk::Label.new(text).tap do |widget|
      widget.xalign = xalign
      css_classes.each { widget.add_css_class(it) }
    end
  end

  def vbox(*children, css: nil)
    Gtk::Box.new(:vertical, 0).tap do |box|
      box.add_css_class(css) if css
      children.compact.each { box.append(it) }
    end
  end

  def hbox(*children, css: nil, spacing: 0)
    Gtk::Box.new(:horizontal, spacing).tap do |box|
      box.add_css_class(css) if css
      children.compact.each { box.append(it) }
    end
  end

  # Overline / title / caption block, split from the body by a hairline,
  # with an optional leading widget (album art) and trailing control.
  # Returns [widget, labels] so callers can update the text later. Long
  # titles and captions end in an ellipsis rather than widening the menu.
  def header(overline, title, caption, trailing: nil, leading: nil)
    labels = [label(overline, "overline"), label(title, "title"), label(caption, "caption")]
    labels.each { it.ellipsize = :end }
    text = vbox(*labels)
    text.hexpand = true
    text.valign = :center
    [hbox(leading, text, trailing, css: "header"), labels]
  end

  # An overline heading a group inside the menu body ("Input", "Apps").
  def section(text) = label(text, "section")

  # A 44px menu row: glyph, label (ellipsized when long), optional trailing
  # caption.
  def row(glyph, text, caption: nil, css: nil)
    text_label = label(text, "row-label").tap do |widget|
      widget.hexpand = true
      widget.ellipsize = :end
    end
    content = hbox(label(glyph, "row-glyph"), text_label, caption && label(caption, "row-caption"))
    Gtk::ListBoxRow.new.tap do |row|
      row.child = content
      row.add_css_class(css) if css
    end
  end

  def list(&on_activate)
    Gtk::ListBox.new.tap do |list|
      list.selection_mode = :none
      list.add_css_class("menu-list")
      list.signal_connect("row-activated") { |_list, row| on_activate.call(row) }
    end
  end

  def separator = Gtk::Separator.new(:horizontal).tap { it.add_css_class("menu-separator") }

  # A hairline inside a list: a row that can't be activated, selected or
  # focused, so clicks and arrow keys pass over it.
  def separator_row
    Gtk::ListBoxRow.new.tap do |row|
      row.child = separator
      row.activatable = false
      row.selectable = false
      row.focusable = false
      row.add_css_class("separator-row")
    end
  end

  # A horizontal 0..max slider (the range can change later with set_range).
  # Yields the value only for changes the user makes (dragging, clicking,
  # keys), never for ones set from code.
  def slider(*css_classes, max: 100, step: 1, &on_change)
    Gtk::Scale.new(:horizontal, Gtk::Adjustment.new(0, 0, max, step, step * 5, 0)).tap do |scale|
      scale.draw_value = false
      scale.hexpand = true
      css_classes.each { scale.add_css_class(it) }
      scale.signal_connect("change-value") do |_scale, _scroll, value|
        on_change.call(value.clamp(scale.adjustment.lower, scale.adjustment.upper))
        false # let the scale move too
      end
    end
  end

  # A square glyph button (transport controls).
  def icon_button(glyph, *css_classes, &on_click)
    button(glyph, "icon-button", *css_classes, &on_click)
  end

  def button(text, *css_classes, &on_click)
    Gtk::Button.new(label: text).tap do |button|
      css_classes.each { button.add_css_class(it) }
      button.signal_connect("clicked") { on_click.call }
    end
  end

  # Fire and forget a command, detached from the menu process.
  def spawn(*argv)
    Process.detach(Process.spawn(*argv, %i[out err] => File::NULL, pgroup: true))
  end

  # Objects with an async call in flight. ruby-gnome keeps an async call's
  # block alive only as a "relative" of the Ruby wrapper it was called on
  # (the subprocess, the stream), and once the method that started the call
  # returns, nothing but that block references the wrapper: the GC can free
  # both while GLib still holds the callback, which then runs a freed Proc
  # (segfaults, "undefined method 'call' for an instance of String"). Holding
  # the wrappers here until the call is done keeps them reachable.
  IN_FLIGHT = Set.new.compare_by_identity

  def hold(*objects) = objects.compact.each { IN_FLIGHT.add(it) }
  def release(*objects) = objects.compact.each { IN_FLIGHT.delete(it) }

  # Run argv without blocking the main loop; yields (ok, output).
  def run(argv, &on_done)
    process = Gio::Subprocess.new(argv, %i[stdout_pipe stderr_merge])
    hold(process)
    process.communicate_utf8_async(nil, nil) do |sp, result|
      _ok, out, _err = sp.communicate_utf8_finish(result)
      on_done.call(sp.successful?, out.to_s)
    ensure
      release(process)
    end
  rescue GLib::Error => e
    release(process)
    on_done.call(false, e.message)
  end

  # Run a long-lived command (playerctl --follow, pactl subscribe) and yield
  # each line it prints, restarting it a few seconds after it exits. The
  # subprocess and its stream are held for as long as it's followed.
  def follow(argv, restart_after: 5, &on_line)
    again = lambda do
      GLib::Timeout.add_seconds(restart_after) do
        follow(argv, restart_after:, &on_line)
        false
      end
    end
    process = Gio::Subprocess.new(argv, %i[stdout_pipe stderr_silence])
    stream = Gio::DataInputStream.new(process.stdout_pipe)
    hold(process, stream)
    restart = lambda do
      release(process, stream)
      again.call
    end
    read = lambda do
      stream.read_line_async(GLib::PRIORITY_DEFAULT, nil) do |source, result|
        line, = source.read_line_finish_utf8(result)
        next restart.call unless line # the command exited

        on_line.call(line)
        read.call
      rescue GLib::Error
        restart.call
      end
    end
    read.call
  rescue GLib::Error
    release(process, stream)
    again.call
  end

  # Collapse a burst of calls into one, `ms` after the last.
  def debounce(ms, &block)
    pending = nil
    lambda do
      GLib::Source.remove(pending) if pending
      pending = GLib::Timeout.add(ms) do
        pending = nil
        block.call
        false
      end
    end
  end

  # Latest-wins for writes from a dragged slider: the returned lambda takes a
  # value and runs the block with it at most once every `ms`, always ending
  # on the last value.
  def coalesce(ms, &write)
    latest = nil
    scheduled = false
    lambda do |value|
      latest = value
      next if scheduled

      scheduled = true
      GLib::Timeout.add(ms) do
        scheduled = false
        write.call(latest)
        false
      end
    end
  end
end
