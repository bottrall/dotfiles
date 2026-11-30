# frozen_string_literal: true

# Sound menu, backed by pactl (PipeWire's pulse server). Header: the output
# device as the title, its port and level as the caption, and a square
# switch (on = sound on). Under it the output volume slider, then Output
# (only with two or more devices), Input, and Apps (one slider per app that's
# playing), and a row that opens pavucontrol. The device in use is in the
# accent, like the connected Wi-Fi network.
#
# No pop-in: the resident process keeps a snapshot current by following
# `pactl subscribe`, so the menu opens rendered and moves when anything else
# changes the volume. Slider writes are coalesced while dragging.

require "json"

module SoundMenu
  module_function

  WIDTH = 360
  FULL = 65_536.0 # PulseAudio's 100% volume
  GLYPHS = {
    output: "\u{F04C3}", input: "\u{F036C}", settings: "\u{F062E}", app: "\u{F057E}",
  }.freeze
  APP_GLYPHS = { "spotify" => "\u{F04C7}", "firefox" => "\u{F0239}" }.freeze
  WEB_GLYPH = "\u{F059F}"
  BROWSERS = %w[zen zen-bin chromium chrome brave vivaldi].freeze
  # Generic PipeWire profile suffixes that only make labels longer.
  SUFFIX = /\s+(?:Analog|Digital|Pro)\s+(?:Stereo|Mono|Surround[\s\d.]*)\z|\s*\((?:stereo|mono)\)\z/i

  # ---- pure helpers ----------------------------------------------------

  def volume_pct(volume)
    values = volume.to_h.values.map { it.fetch("value", 0) }
    values.empty? ? 0 : (values.sum / values.size / FULL * 100).round
  end

  def short_label(description) = description.to_s.sub(SUFFIX, "")

  def device(entry, default_name)
    props = entry.fetch("properties", {})
    description = entry.fetch("description", entry.fetch("name"))
    { name: entry.fetch("name"), nick: props["device.nick"], description:,
      label: short_label(description), volume: volume_pct(entry["volume"]),
      mute: entry["mute"] == true, default: entry.fetch("name") == default_name }
  end

  def parse_sinks(json, default_name) = JSON.parse(json).map { device(it, default_name) }.sort_by { it[:label] }

  # Real inputs only: no monitors of outputs, no hardware loopback monitors.
  def parse_sources(json, default_name)
    JSON.parse(json).map { device(it, default_name) }
        .reject { it[:name].end_with?(".monitor") || it[:description].match?(/\bMonitor\b/) }
        .sort_by { it[:label] }
  end

  # One entry per app, with every stream it has open.
  def parse_apps(json)
    JSON.parse(json).group_by { it.dig("properties", "application.name").to_s }
        .reject { |name, _| name.empty? }
        .map do |name, streams|
          { name:, binary: streams.first.dig("properties", "application.process.binary").to_s,
            indices: streams.map { it.fetch("index") },
            volume: streams.map { volume_pct(it["volume"]) }.max }
        end
        .sort_by { it[:name].downcase }
  rescue JSON::ParserError
    []
  end

  def app_glyph(app)
    key = [app[:binary], app[:name]].map(&:downcase).find { APP_GLYPHS.key?(it) || BROWSERS.include?(it) }
    return GLYPHS[:app] unless key

    APP_GLYPHS.fetch(key, WEB_GLYPH)
  end

  def default_sink(snapshot) = snapshot&.fetch(:sinks)&.then { |sinks| sinks.find { it[:default] } || sinks.first }

  # Title and caption: the device's short name, then its port and level.
  def header_text(sink)
    return ["No output", "No sound device found"] unless sink

    title = sink[:nick] || sink[:label]
    detail = sink[:description].delete_prefix(title).strip
    [title, [detail, sink[:mute] ? "Muted" : "#{sink[:volume]}%"].reject(&:empty?).join(" · ")]
  end

  def device_caption(device)
    return nil unless device[:default]

    device[:mute] ? "In use · Muted" : "In use"
  end

  # What the lists show; they're rebuilt only when this changes (levels
  # update in place).
  def signature(snapshot)
    %i[sinks sources].map { |k| snapshot[k].map { [it[:name], it[:default], it[:mute]] } } +
      [snapshot[:apps].map { [it[:name], it[:indices]] }]
  end

  # ---- effects ---------------------------------------------------------

  def pactl(*args, &on_done) = MenuUI.run(["pactl", *args]) { |_ok, out| on_done.call(out.strip) }

  def fetch(&on_done)
    pactl("get-default-sink") do |default_sink|
      pactl("get-default-source") do |default_source|
        pactl("-f", "json", "list", "sinks") do |sinks|
          pactl("-f", "json", "list", "sources") do |sources|
            pactl("-f", "json", "list", "sink-inputs") do |inputs|
              on_done.call({ sinks: parse_sinks(sinks, default_sink), sources: parse_sources(sources, default_source),
                             apps: parse_apps(inputs) })
            rescue JSON::ParserError, KeyError
              nil # pactl failed (server restarting); the next event retries
            end
          end
        end
      end
    end
  end

  # Keep cache[:sound] current for the life of the menus process.
  # cache[:on_change], when set by an open menu, is called after each update.
  def watch(cache)
    refresh = MenuUI.debounce(100) do
      fetch do |snapshot|
        cache[:sound] = snapshot
        cache[:on_change]&.call
      end
    end
    MenuUI.follow(%w[pactl subscribe]) { |line| refresh.call if line.match?(/\b(?:sink|source|server)\b/) }
    refresh.call
  end

  # ---- UI --------------------------------------------------------------

  def build(app, offset:, close:, cache:, **)
    MenuUI.dropdown(app, width: WIDTH, offset:).tap do |window|
      alive = true
      state = { shown: nil, syncing: false, touched: {} }
      touch = ->(key) { state[:touched][key] = Time.now }
      # Don't move a slider the user is dragging when their own change echoes
      # back through pactl subscribe.
      settled = ->(key) { Time.now - state[:touched].fetch(key, Time.at(0)) > 0.6 }

      switch = Gtk::Switch.new.tap { it.valign = :center }
      header, (_overline, title, caption) = MenuUI.header("Sound", "", "", trailing: switch)

      set_volume = MenuUI.coalesce(40) { |value| MenuUI.spawn("pactl", "set-sink-volume", "@DEFAULT_SINK@", "#{value.round}%") }
      volume = MenuUI.slider("level") do |value|
        touch.call(:volume)
        set_volume.call(value)
      end
      volume_box = MenuUI.vbox(volume, css: "volume")

      switch.signal_connect("state-set") do |_switch, on|
        next false if state[:syncing]

        MenuUI.spawn("pactl", "set-sink-mute", "@DEFAULT_SINK@", on ? "0" : "1")
        false
      end

      rows = {}
      outputs = MenuUI.list { |row| rows[row]&.then { MenuUI.spawn("pactl", "set-default-sink", it[:name]) } }
      inputs = MenuUI.list { |row| rows[row]&.then { MenuUI.spawn("pactl", "set-default-source", it[:name]) } }
      apps = MenuUI.vbox(css: "slider-list")
      app_sliders = {}
      output_group = MenuUI.vbox(MenuUI.section("Output"), outputs)
      input_group = MenuUI.vbox(MenuUI.section("Input"), inputs)
      app_group = MenuUI.vbox(MenuUI.section("Apps"), apps)

      settings = MenuUI.list do
        close.call
        MenuUI.spawn("pavucontrol")
      end
      settings.append(MenuUI.row(GLYPHS[:settings], "Sound settings", caption: "pavucontrol"))

      clear = lambda do |container|
        while (child = container.first_child)
          container.remove(child)
        end
      end

      device_rows = lambda do |list, devices, glyph|
        clear.call(list)
        devices.each do |d|
          row = MenuUI.row(glyph, d[:label], caption: device_caption(d), css: d[:default] ? "active" : nil)
          rows[row] = d
          list.append(row)
        end
      end

      app_row = lambda do |entry|
        pct = MenuUI.label("", "row-caption", xalign: 1.0)
        write = MenuUI.coalesce(40) do |value|
          entry[:indices].each { MenuUI.spawn("pactl", "set-sink-input-volume", it.to_s, "#{value.round}%") }
        end
        slider = MenuUI.slider("level", "mini") do |value|
          touch.call(entry[:name])
          pct.text = "#{value.round}%"
          write.call(value)
        end
        name = MenuUI.label(entry[:name], "row-label").tap { it.ellipsize = :end }
        app_sliders[entry[:name]] = [slider, pct]
        MenuUI.hbox(MenuUI.label(app_glyph(entry), "row-glyph"), name, slider, pct, css: "slider-row")
      end

      render = lambda do
        snapshot = cache[:sound]
        sink = default_sink(snapshot)
        title.text, caption.text = header_text(sink)
        next unless snapshot && sink

        state[:syncing] = true
        switch.active = !sink[:mute]
        state[:syncing] = false
        volume.value = sink[:volume] if settled.call(:volume)
        sink[:mute] ? volume.add_css_class("muted") : volume.remove_css_class("muted")

        unless signature(snapshot) == state[:shown]
          state[:shown] = signature(snapshot)
          rows.clear
          app_sliders.clear
          device_rows.call(outputs, snapshot[:sinks], GLYPHS[:output])
          device_rows.call(inputs, snapshot[:sources], GLYPHS[:input])
          clear.call(apps)
          snapshot[:apps].each { apps.append(app_row.call(it)) }
        end
        output_group.visible = snapshot[:sinks].size > 1
        input_group.visible = snapshot[:sources].any?
        app_group.visible = snapshot[:apps].any?
        snapshot[:apps].each do |entry|
          slider, pct = app_sliders[entry[:name]]
          next unless slider && settled.call(entry[:name])

          slider.value = entry[:volume]
          pct.text = "#{entry[:volume]}%"
        end
      end

      cache[:on_change] = -> { render.call if alive }
      window.signal_connect("destroy") do
        alive = false
        cache[:on_change] = nil
      end

      body = MenuUI.vbox(output_group, input_group, app_group, css: "sound-body")
      window.child = MenuUI.vbox(header, volume_box, body, MenuUI.separator, settings)
      render.call
    end
  end
end
