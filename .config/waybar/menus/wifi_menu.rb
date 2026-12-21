# frozen_string_literal: true

module WifiMenu
  extend self

  ROW_HEIGHT = 44
  VISIBLE_ROWS = 8
  LIST_PADDING = 16

  def nmcli(argv, &) = MenuUI.run(argv, &)

  def fetch(rescan: false, &on_done)
    nmcli(%w[nmcli radio wifi]) do |_ok, radio|
      next yield(Dotfiles::Menus::Wifi::OFF) unless radio.strip == 'enabled'

      gather(rescan:) { |outputs| yield(Dotfiles::Menus::Wifi.snapshot(**outputs)) }
    end
  end

  def gather(rescan:)
    list = %w[nmcli -t -f IN-USE,SSID,SIGNAL,SECURITY device wifi list --rescan] + [rescan ? 'yes' : 'no']
    nmcli(%w[nmcli -t -f NAME,TYPE connection show]) do |_saved_ok, saved|
      nmcli(%w[nmcli -t -f NAME,TYPE connection show --active]) do |_active_ok, active|
        nmcli(list) do |_list_ok, networks|
          nmcli(%w[nmcli -g GENERAL.TYPE,IP4.ADDRESS device show]) do |_devices_ok, devices|
            yield({ saved:, active:, list: networks, devices: })
          end
        end
      end
    end
  end

  def password_form
    entry = Gtk::PasswordEntry.new.tap do |field|
      field.show_peek_icon = true
      field.hexpand = true
    end
    prompt = MenuUI.label('', 'caption')
    submit = MenuUI.button('Connect', 'menu-button', 'primary')
    box = MenuUI.vbox(prompt, MenuUI.hbox(entry, submit, spacing: 8), css: 'password')
    box.visible = false
    [box, prompt, entry, submit]
  end

  def scroller
    Gtk::ScrolledWindow.new.tap do |scrolled|
      scrolled.set_policy(:never, :automatic)
      height = (VISIBLE_ROWS * ROW_HEIGHT) + LIST_PADDING
      scrolled.min_content_height = height
      scrolled.max_content_height = height
    end
  end

  def build(app, offset:, cache:, **)
    MenuUI.dropdown(app, width: 360, offset:).tap do |window|
      alive = true
      window.signal_connect('destroy') { alive = false }

      radio = Gtk::Switch.new.tap { it.valign = :center }
      header, (_overline, title, caption) = MenuUI.header('Wi-Fi', '', '', trailing: radio)
      password_box, password_label, password_entry, connect_button = password_form

      rows = {}
      state = { pending: nil, shown: nil, syncing: false }
      list = nil

      set_status = lambda do |text, error: false|
        caption.text = text
        error ? caption.add_css_class('error') : caption.remove_css_class('error')
      end

      networks = scroller
      disconnect = MenuUI.button('Disconnect', 'menu-button')
      footer = MenuUI.vbox(disconnect, css: 'footer')

      render_rows = lambda do |snapshot|
        rows.clear
        MenuUI.clear(list)
        snapshot.networks.each do |network|
          row = MenuUI.row(
            Dotfiles::Menus::Wifi.signal_glyph(network.signal),
            network.ssid,
            caption: Dotfiles::Menus::Wifi.caption_for(network),
            css: network.active ? 'active' : nil
          )
          rows[row] = network
          list.append(row)
        end
      end

      show = lambda do |snapshot|
        title.text, status = Dotfiles::Menus::Wifi.header_text(snapshot)
        set_status.call(status)
        next if snapshot.nil? || Dotfiles::Menus::Wifi.signature(snapshot) == state[:shown]

        state[:shown] = Dotfiles::Menus::Wifi.signature(snapshot)
        state[:syncing] = true
        radio.active = snapshot.enabled
        state[:syncing] = false
        networks.visible = snapshot.enabled
        footer.visible = snapshot.networks.any?(&:active)
        render_rows.call(snapshot)
      end

      refresh = lambda do |rescan: false|
        fetch(rescan:) do |snapshot|
          cache[:snapshot] = snapshot
          show.call(snapshot) if alive
        end
      end

      connect = lambda do |network, password = nil|
        password_box.visible = false
        set_status.call("Connecting to #{network.ssid}…")
        nmcli(Dotfiles::Menus::Wifi.connect_argv(network, password)) do |ok, _out|
          next unless alive
          next refresh.call if ok

          set_status.call("Couldn't connect to #{network.ssid}", error: true)
        end
      end

      ask_password = lambda do |network|
        state[:pending] = network
        password_label.text = "Password for #{network.ssid}"
        password_entry.text = ''
        password_box.visible = true
        password_entry.grab_focus
      end
      submit = lambda do
        network = state[:pending]
        connect.call(network, password_entry.text) if network && !password_entry.text.empty?
      end
      password_entry.signal_connect('activate') { submit.call }
      connect_button.signal_connect('clicked') { submit.call }

      list = MenuUI.list do |row|
        network = rows[row]
        next unless network && !network.active

        network.secure && !network.saved ? ask_password.call(network) : connect.call(network)
      end
      networks.child = list

      disconnect.signal_connect('clicked') do
        name = cache[:snapshot]&.active_name
        next unless name

        set_status.call('Disconnecting…')
        nmcli(['nmcli', 'connection', 'down', 'id', name]) { refresh.call if alive }
      end

      radio.signal_connect('state-set') do |_switch, on|
        next false if state[:syncing]

        set_status.call(on ? 'Turning Wi-Fi on…' : 'Turning Wi-Fi off…')
        nmcli(['nmcli', 'radio', 'wifi', on ? 'on' : 'off']) do
          GLib::Timeout.add(on ? 1500 : 300) do
            refresh.call(rescan: on) if alive
            false
          end
        end
        false
      end

      window.child = MenuUI.vbox(header, password_box, networks, footer)
      footer.visible = false
      show.call(cache[:snapshot])
      refresh.call
      GLib::Timeout.add(200) do
        refresh.call(rescan: true) if alive
        false
      end
    end
  end
end
