# frozen_string_literal: true

module SoundMenu
  extend self

  WIDTH = 360
  GLYPHS = Dotfiles::Menus::Sound::GLYPHS

  def pactl(*args) = MenuUI.run(['pactl', *args]) { |_ok, out| yield out.strip }

  def fetch(&)
    pactl('get-default-sink') do |default_sink|
      pactl('get-default-source') do |default_source|
        pactl('-f', 'json', 'list', 'sinks') do |sinks|
          pactl('-f', 'json', 'list', 'sources') do |sources|
            pactl('-f', 'json', 'list', 'sink-inputs') do |inputs|
              snapshot = Dotfiles::Menus::Sound.snapshot(default_sink:, default_source:, sinks:, sources:, inputs:)
              yield(snapshot) if snapshot
            end
          end
        end
      end
    end
  end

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

  def build(app, offset:, close:, cache:, **)
    MenuUI.dropdown(app, width: WIDTH, offset:).tap do |window|
      alive = true
      state = { shown: nil, syncing: false, touched: {} }
      touch = ->(key) { state[:touched][key] = Time.now }
      settled = ->(key) { Time.now - state[:touched].fetch(key, Time.at(0)) > 0.6 }

      switch = Gtk::Switch.new.tap { it.valign = :center }
      header, (_overline, title, caption) = MenuUI.header('Sound', '', '', trailing: switch)

      set_volume = MenuUI.coalesce(40) do |value|
        MenuUI.spawn('pactl', 'set-sink-volume', '@DEFAULT_SINK@', "#{value.round}%")
      end
      volume = MenuUI.slider('level') do |value|
        touch.call(:volume)
        set_volume.call(value)
      end
      volume_box = MenuUI.vbox(volume, css: 'volume')

      switch.signal_connect('state-set') do |_switch, on|
        next false if state[:syncing]

        MenuUI.spawn('pactl', 'set-sink-mute', '@DEFAULT_SINK@', on ? '0' : '1')
        false
      end

      rows = {}
      outputs = MenuUI.list { |row| rows[row]&.then { MenuUI.spawn('pactl', 'set-default-sink', it.name) } }
      inputs = MenuUI.list { |row| rows[row]&.then { MenuUI.spawn('pactl', 'set-default-source', it.name) } }
      apps = MenuUI.vbox(css: 'slider-list')
      app_sliders = {}
      output_group = MenuUI.vbox(MenuUI.section('Output'), outputs)
      input_group = MenuUI.vbox(MenuUI.section('Input'), inputs)
      app_group = MenuUI.vbox(MenuUI.section('Apps'), apps)

      settings = MenuUI.list do
        close.call
        MenuUI.spawn('pavucontrol')
      end
      settings.append(MenuUI.row(GLYPHS.fetch(:settings), 'Sound settings', caption: 'pavucontrol'))

      device_rows = lambda do |list, devices, glyph|
        MenuUI.clear(list)
        devices.each do |device|
          row = MenuUI.row(
            glyph,
            device.label,
            caption: Dotfiles::Menus::Sound.device_caption(device),
            css: device.default ? 'active' : nil
          )
          rows[row] = device
          list.append(row)
        end
      end

      app_row = lambda do |entry|
        pct = MenuUI.label('', 'row-caption', xalign: 1.0)
        write = MenuUI.coalesce(40) do |value|
          entry.indices.each { MenuUI.spawn('pactl', 'set-sink-input-volume', it.to_s, "#{value.round}%") }
        end
        slider = MenuUI.slider('level', 'mini') do |value|
          touch.call(entry.name)
          pct.text = "#{value.round}%"
          write.call(value)
        end
        name = MenuUI.label(entry.name, 'row-label').tap { it.ellipsize = :end }
        app_sliders[entry.name] = [slider, pct]
        glyph = MenuUI.label(Dotfiles::Menus::Sound.app_glyph(entry), 'row-glyph')
        MenuUI.hbox(glyph, name, slider, pct, css: 'slider-row')
      end

      render = lambda do
        snapshot = cache[:sound]
        sink = Dotfiles::Menus::Sound.default_sink(snapshot)
        title.text, caption.text = Dotfiles::Menus::Sound.header_text(sink)
        next unless snapshot && sink

        state[:syncing] = true
        switch.active = !sink.mute
        state[:syncing] = false
        volume.value = sink.volume if settled.call(:volume)
        sink.mute ? volume.add_css_class('muted') : volume.remove_css_class('muted')

        unless Dotfiles::Menus::Sound.signature(snapshot) == state[:shown]
          state[:shown] = Dotfiles::Menus::Sound.signature(snapshot)
          rows.clear
          app_sliders.clear
          device_rows.call(outputs, snapshot.sinks, GLYPHS.fetch(:output))
          device_rows.call(inputs, snapshot.sources, GLYPHS.fetch(:input))
          MenuUI.clear(apps)
          snapshot.apps.each { apps.append(app_row.call(it)) }
        end
        output_group.visible = snapshot.sinks.size > 1
        input_group.visible = snapshot.sources.any?
        app_group.visible = snapshot.apps.any?
        snapshot.apps.each do |entry|
          slider, pct = app_sliders[entry.name]
          next unless slider && settled.call(entry.name)

          slider.value = entry.volume
          pct.text = "#{entry.volume}%"
        end
      end

      cache[:on_change] = -> { render.call if alive }
      window.signal_connect('destroy') do
        alive = false
        cache[:on_change] = nil
      end

      body = MenuUI.vbox(output_group, input_group, app_group, css: 'sound-body')
      window.child = MenuUI.vbox(header, volume_box, body, MenuUI.separator, settings)
      render.call
    end
  end
end
