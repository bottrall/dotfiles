# frozen_string_literal: true

module Dotfiles::Menus::Wifi
  SIGNAL_GLYPHS = ["\u{F092F}", "\u{F091F}", "\u{F0922}", "\u{F0925}", "\u{F0928}"].freeze #: Array[String]
  LOCK_GLYPH = "\u{F033E}" #: String
  WIFI_TYPE = '802-11-wireless' #: String
  FIELD_BREAK = "\u0000" #: String

  Network = Data.define(
    :ssid, #: String
    :signal, #: Integer
    :secure, #: bool
    :active, #: bool
    :saved #: bool
  )

  Snapshot = Data.define(
    :enabled, #: bool
    :active_name, #: String?
    :ip, #: String?
    :networks #: Array[Network]
  )

  OFF = Snapshot.new(enabled: false, active_name: nil, ip: nil, networks: []) #: Snapshot

  extend self

  # @rbs line: String
  # @rbs return: Array[String]
  def split_terse(line)
    line.gsub(/\\(.)|:/) { |match| match == ':' ? FIELD_BREAK : match[1].to_s }.split(FIELD_BREAK, -1)
  end

  # @rbs output: String
  # @rbs return: Array[String]
  def wifi_names(output)
    output.lines.map { split_terse(it.chomp) }.select { it[1] == WIFI_TYPE }.map { it.fetch(0) }
  end

  # @rbs output: String
  # @rbs saved: Array[String]
  # @rbs return: Array[Network]
  def parse_networks(output, saved)
    output.lines.map { split_terse(it.chomp) }
          .select { it.size >= 4 && !it.fetch(1).empty? }
          .map { network(it, saved) }
          .group_by(&:ssid)
          .filter_map { |_, points| points.max_by { [it.active ? 1 : 0, it.signal] } }
          .sort_by { [it.active ? 0 : 1, it.saved ? 0 : 1, -it.signal] }
  end

  # @rbs output: String
  # @rbs return: String?
  def wifi_ip(output)
    block = output.split(/\n\s*\n/).map { it.lines.map(&:strip) }.find { it.first == 'wifi' }
    block.to_a.fetch(1, '').split(' | ').first.to_s.split('/').first
  end

  # @rbs saved: String
  # @rbs active: String
  # @rbs list: String
  # @rbs devices: String
  # @rbs return: Snapshot
  def snapshot(saved:, active:, list:, devices:)
    Snapshot.new(
      enabled: true,
      active_name: wifi_names(active).first,
      ip: wifi_ip(devices),
      networks: parse_networks(list, wifi_names(saved))
    )
  end

  # @rbs signal: Integer
  # @rbs return: String
  def signal_glyph(signal) = SIGNAL_GLYPHS.fetch(signal.clamp(0, 99) / 20)

  # @rbs network: Network
  # @rbs return: String?
  def caption_for(network)
    return 'Connected' if network.active
    return 'Saved' if network.saved

    network.secure ? LOCK_GLYPH : nil
  end

  # @rbs network: Network
  # @rbs password: String?
  # @rbs return: Array[String]
  def connect_argv(network, password = nil)
    return ['nmcli', 'connection', 'up', 'id', network.ssid] if network.saved
    return ['nmcli', 'device', 'wifi', 'connect', network.ssid, 'password', password] if password

    ['nmcli', 'device', 'wifi', 'connect', network.ssid]
  end

  # @rbs snapshot: Snapshot
  # @rbs return: Array[untyped]
  def signature(snapshot)
    [snapshot.enabled, snapshot.networks.map { [it.ssid, it.active, it.saved, it.secure, it.signal / 20] }]
  end

  # @rbs snapshot: Snapshot?
  # @rbs return: [String, String]
  def header_text(snapshot)
    return ['Wi-Fi', 'Scanning…'] if snapshot.nil?
    return ['Wi-Fi is off', 'Turn it on to see networks'] unless snapshot.enabled

    active = snapshot.networks.find(&:active)
    return ['Not connected', 'Choose a network'] unless active

    [active.ssid, ["Signal #{active.signal}%", snapshot.ip.to_s].reject(&:empty?).join(' · ')]
  end

  private

  # @rbs fields: Array[String]
  # @rbs saved: Array[String]
  # @rbs return: Network
  def network(fields, saved)
    in_use, ssid, signal, security = fields #: [String, String, String, String]
    Network.new(
      ssid:,
      signal: signal.to_i,
      secure: !['', '--'].include?(security),
      active: in_use == '*',
      saved: saved.include?(ssid)
    )
  end
end
