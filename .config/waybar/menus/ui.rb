# frozen_string_literal: true

require 'yaml'

LayerShell = Module.new
GObjectIntrospection::Loader.new(LayerShell).load('Gtk4LayerShell')

module MenuUI
  extend self

  TOKENS_PATH = File.expand_path('~/.config/hotglass/tokens.yml')
  IN_FLIGHT = Set.new.compare_by_identity

  def overlay_offset
    YAML.load_file(TOKENS_PATH).fetch('overlay_offset', 24)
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

  def dropdown(app, width:, offset:)
    Gtk::ApplicationWindow.new(app).tap do |window|
      window.decorated = false
      window.resizable = false
      window.add_css_class('hotglass-menu')
      window.set_default_size(width, -1)
      make_layer(
        window,
        namespace: 'hotglass-menu',
        anchors: [LayerShell::Edge::TOP, LayerShell::Edge::RIGHT],
        keyboard: LayerShell::KeyboardMode::ON_DEMAND,
        margin: offset
      )
    end
  end

  def place_at(window, left)
    return unless LayerShell.supported?

    LayerShell.set_anchor(window, LayerShell::Edge::RIGHT, false)
    LayerShell.set_anchor(window, LayerShell::Edge::LEFT, true)
    LayerShell.set_margin(window, LayerShell::Edge::LEFT, left)
  end

  def catcher(app, &)
    Gtk::ApplicationWindow.new(app).tap do |catcher|
      catcher.decorated = false
      catcher.add_css_class('hotglass-menu-catcher')
      edges = LayerShell::Edge
      make_layer(
        catcher,
        namespace: 'hotglass-menu-catcher',
        anchors: [edges::TOP, edges::BOTTOM, edges::LEFT, edges::RIGHT],
        keyboard: LayerShell::KeyboardMode::NONE,
        exclusive: -1
      )
      catcher.child = filler
      catcher.add_controller(any_click(&))
    end
  end

  def filler
    Gtk::Box.new(:vertical, 0).tap do |fill|
      fill.hexpand = true
      fill.vexpand = true
    end
  end

  def any_click(&)
    Gtk::GestureClick.new.tap do |click|
      click.button = 0
      click.signal_connect('pressed', &)
    end
  end

  def on_escape(window)
    keys = Gtk::EventControllerKey.new
    keys.signal_connect('key-pressed') do |_controller, keyval, _keycode, _state|
      next false unless keyval == Gdk::Keyval::KEY_Escape

      yield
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

  def header(overline, title, caption, trailing: nil, leading: nil)
    labels = [label(overline, 'overline'), label(title, 'title'), label(caption, 'caption')]
    labels.each { it.ellipsize = :end }
    text = vbox(*labels)
    text.hexpand = true
    text.valign = :center
    [hbox(leading, text, trailing, css: 'header'), labels]
  end

  def section(text) = label(text, 'section')

  def row(glyph, text, caption: nil, css: nil)
    text_label = label(text, 'row-label').tap do |widget|
      widget.hexpand = true
      widget.ellipsize = :end
    end
    content = hbox(label(glyph, 'row-glyph'), text_label, caption && label(caption, 'row-caption'))
    Gtk::ListBoxRow.new.tap do |row|
      row.child = content
      row.add_css_class(css) if css
    end
  end

  def list
    Gtk::ListBox.new.tap do |list|
      list.selection_mode = :none
      list.add_css_class('menu-list')
      list.signal_connect('row-activated') { |_list, row| yield row }
    end
  end

  def clear(container)
    while (child = container.first_child)
      container.remove(child)
    end
  end

  def separator = Gtk::Separator.new(:horizontal).tap { it.add_css_class('menu-separator') }

  def separator_row
    Gtk::ListBoxRow.new.tap do |row|
      row.child = separator
      row.activatable = false
      row.selectable = false
      row.focusable = false
      row.add_css_class('separator-row')
    end
  end

  def slider(*css_classes, max: 100, step: 1)
    Gtk::Scale.new(:horizontal, Gtk::Adjustment.new(0, 0, max, step, step * 5, 0)).tap do |scale|
      scale.draw_value = false
      scale.hexpand = true
      css_classes.each { scale.add_css_class(it) }
      scale.signal_connect('change-value') do |_scale, _scroll, value|
        yield value.clamp(scale.adjustment.lower, scale.adjustment.upper)
        false
      end
    end
  end

  def icon_button(glyph, *css_classes, &) = button(glyph, 'icon-button', *css_classes, &)

  def button(text, *css_classes, &on_click)
    Gtk::Button.new(label: text).tap do |button|
      css_classes.each { button.add_css_class(it) }
      button.signal_connect('clicked', &on_click) if on_click
    end
  end

  def spawn(*argv)
    Process.detach(Process.spawn(*argv, %i[out err] => File::NULL, pgroup: true))
  end

  def hold(*objects) = objects.compact.each { IN_FLIGHT.add(it) }

  def release(*objects) = objects.compact.each { IN_FLIGHT.delete(it) }

  def run(argv, &)
    process = Gio::Subprocess.new(argv, %i[stdout_pipe stderr_merge])
    hold(process)
    process.communicate_utf8_async(nil, nil) do |subprocess, result|
      _ok, out, _err = subprocess.communicate_utf8_finish(result)
      yield(subprocess.successful?, out.to_s)
    ensure
      release(process)
    end
  rescue GLib::Error => e
    release(process)
    yield(false, e.message)
  end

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
    read_lines(stream, restart, &on_line)
  rescue GLib::Error
    release(process, stream)
    again.call
  end

  def read_lines(stream, restart, &)
    stream.read_line_async(GLib::PRIORITY_DEFAULT, nil) do |source, result|
      line, = source.read_line_finish_utf8(result)
      next restart.call unless line

      yield(line)
      read_lines(stream, restart, &)
    rescue GLib::Error
      restart.call
    end
  end

  def debounce(milliseconds)
    pending = nil
    lambda do
      GLib::Source.remove(pending) if pending
      pending = GLib::Timeout.add(milliseconds) do
        pending = nil
        yield
        false
      end
    end
  end

  def coalesce(milliseconds)
    latest = nil
    scheduled = false
    lambda do |value|
      latest = value
      next if scheduled

      scheduled = true
      GLib::Timeout.add(milliseconds) do
        scheduled = false
        yield latest
        false
      end
    end
  end
end
