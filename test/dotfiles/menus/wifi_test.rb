# frozen_string_literal: true

require 'test_helper'

describe Dotfiles::Menus::Wifi do
  def network(ssid: 'home', signal: 70, secure: true, active: false, saved: false)
    Dotfiles::Menus::Wifi::Network.new(ssid:, signal:, secure:, active:, saved:)
  end

  def snapshot(networks: [network(active: true)], ip: '192.168.1.5', enabled: true)
    Dotfiles::Menus::Wifi::Snapshot.new(enabled:, active_name: 'home', ip:, networks:)
  end

  let(:list) do
    <<~NMCLI
      *:home:70:WPA2
       :home:90:WPA2
       :cafe\\:2:40:
       ::99:WPA2
       :work:55:WPA2
       :short
    NMCLI
  end

  describe '.split_terse' do
    it 'splits on bare colons and unescapes the rest' do
      assert_equal ['a:b', 'c\\d', ''], Dotfiles::Menus::Wifi.split_terse('a\\:b:c\\\\d:')
    end
  end

  describe '.wifi_names' do
    it 'keeps only Wi-Fi connections' do
      output = "home:802-11-wireless\nWired:802-3-ethernet\n"

      assert_equal ['home'], Dotfiles::Menus::Wifi.wifi_names(output)
    end
  end

  describe '.parse_networks' do
    it 'keeps the connected access point, drops hidden ones, and sorts connected, saved, then by signal' do
      names = Dotfiles::Menus::Wifi.parse_networks(list, ['work']).map { [it.ssid, it.signal] }

      assert_equal [['home', 70], ['work', 55], ['cafe:2', 40]], names
    end

    it 'treats a network with no security as open' do
      cafe = Dotfiles::Menus::Wifi.parse_networks(list, []).find { it.ssid == 'cafe:2' }

      refute cafe.secure
    end
  end

  describe '.wifi_ip' do
    it 'gives the Wi-Fi device address without its prefix length' do
      output = "ethernet\n10.0.0.2/24\n\nwifi\n192.168.1.5/24 | 192.168.1.6/24\n"

      assert_equal '192.168.1.5', Dotfiles::Menus::Wifi.wifi_ip(output)
    end

    it 'gives nothing without a Wi-Fi address' do
      assert_nil Dotfiles::Menus::Wifi.wifi_ip("wifi\n\n")
    end
  end

  describe '.snapshot' do
    it 'gathers the state the menu shows' do
      result = Dotfiles::Menus::Wifi.snapshot(
        saved: "work:802-11-wireless\n", active: "home:802-11-wireless\n", list:, devices: "wifi\n10.1.1.1/24\n"
      )

      assert_equal ['home', '10.1.1.1', 3], [result.active_name, result.ip, result.networks.size]
    end
  end

  describe '.signal_glyph' do
    it 'picks a glyph per 20 points of signal' do
      assert_equal Dotfiles::Menus::Wifi::SIGNAL_GLYPHS.last, Dotfiles::Menus::Wifi.signal_glyph(100)
    end
  end

  describe '.caption_for' do
    it 'marks the connected network' do
      assert_equal 'Connected', Dotfiles::Menus::Wifi.caption_for(network(active: true))
    end

    it 'marks a saved network' do
      assert_equal 'Saved', Dotfiles::Menus::Wifi.caption_for(network(saved: true))
    end

    it 'shows a lock on a new secured network' do
      assert_equal Dotfiles::Menus::Wifi::LOCK_GLYPH, Dotfiles::Menus::Wifi.caption_for(network)
    end

    it 'shows nothing on a new open network' do
      assert_nil Dotfiles::Menus::Wifi.caption_for(network(secure: false))
    end
  end

  describe '.connect_argv' do
    it 'brings a saved connection up' do
      assert_equal %w[nmcli connection up id home], Dotfiles::Menus::Wifi.connect_argv(network(saved: true))
    end

    it 'connects with a password' do
      assert_equal %w[nmcli device wifi connect home password hunter2],
                   Dotfiles::Menus::Wifi.connect_argv(network, 'hunter2')
    end

    it 'connects to an open network' do
      assert_equal %w[nmcli device wifi connect home], Dotfiles::Menus::Wifi.connect_argv(network)
    end
  end

  describe '.signature' do
    it 'counts signal by glyph step' do
      assert_equal Dotfiles::Menus::Wifi.signature(snapshot(networks: [network(signal: 61)])),
                   Dotfiles::Menus::Wifi.signature(snapshot(networks: [network(signal: 79)]))
    end
  end

  describe '.header_text' do
    it 'waits for the first fetch' do
      assert_equal ['Wi-Fi', 'Scanning…'], Dotfiles::Menus::Wifi.header_text(nil)
    end

    it 'says the radio is off' do
      assert_equal ['Wi-Fi is off', 'Turn it on to see networks'], Dotfiles::Menus::Wifi.header_text(Dotfiles::Menus::Wifi::OFF)
    end

    it 'asks for a network when none is connected' do
      assert_equal ['Not connected', 'Choose a network'],
                   Dotfiles::Menus::Wifi.header_text(snapshot(networks: [network]))
    end

    it 'names the connected network with its signal and address' do
      assert_equal ['home', 'Signal 70% · 192.168.1.5'], Dotfiles::Menus::Wifi.header_text(snapshot)
    end

    it 'leaves out a missing address' do
      assert_equal ['home', 'Signal 70%'], Dotfiles::Menus::Wifi.header_text(snapshot(ip: nil))
    end
  end
end
