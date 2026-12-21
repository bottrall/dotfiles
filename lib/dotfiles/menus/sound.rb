# frozen_string_literal: true

require 'json'

module Dotfiles::Menus::Sound
  FULL = 65_536.0 #: Float
  GLYPHS = {
    output: "\u{F04C3}", input: "\u{F036C}", settings: "\u{F062E}", app: "\u{F057E}"
  }.freeze #: Hash[Symbol, String]
  APP_GLYPHS = { 'spotify' => "\u{F04C7}", 'firefox' => "\u{F0239}" }.freeze #: Hash[String, String]
  WEB_GLYPH = "\u{F059F}" #: String
  BROWSERS = %w[zen zen-bin chromium chrome brave vivaldi].freeze #: Array[String]
  SUFFIX = /\s+(?:Analog|Digital|Pro)\s+(?:Stereo|Mono|Surround[\s\d.]*)\z|\s*\((?:stereo|mono)\)\z/i #: Regexp

  Device = Data.define(
    :name, #: String
    :nick, #: String?
    :description, #: String
    :label, #: String
    :volume, #: Integer
    :mute, #: bool
    :default #: bool
  )

  App = Data.define(
    :name, #: String
    :binary, #: String
    :indices, #: Array[Integer]
    :volume #: Integer
  )

  Snapshot = Data.define(
    :sinks, #: Array[Device]
    :sources, #: Array[Device]
    :apps #: Array[App]
  )

  extend self

  # @rbs volume: Hash[String, Hash[String, untyped]]?
  # @rbs return: Integer
  def volume_pct(volume)
    values = volume.to_h.values.map { it.fetch('value', 0).to_f }
    values.empty? ? 0 : (values.sum / values.size / FULL * 100).round
  end

  # @rbs description: String
  # @rbs return: String
  def short_label(description) = description.sub(SUFFIX, '')

  # @rbs entry: Hash[String, untyped]
  # @rbs default_name: String
  # @rbs return: Device
  def device(entry, default_name)
    name = entry.fetch('name').to_s
    description = entry.fetch('description', name).to_s
    Device.new(
      name:,
      nick: entry.dig('properties', 'device.nick'),
      description:,
      label: short_label(description),
      volume: volume_pct(entry['volume']),
      mute: entry['mute'] == true,
      default: name == default_name
    )
  end

  # @rbs json: String
  # @rbs default_name: String
  # @rbs return: Array[Device]
  def parse_sinks(json, default_name) = entries(json).map { device(it, default_name) }.sort_by(&:label)

  # @rbs json: String
  # @rbs default_name: String
  # @rbs return: Array[Device]
  def parse_sources(json, default_name)
    entries(json).map { device(it, default_name) }
                 .reject { it.name.end_with?('.monitor') || it.description.match?(/\bMonitor\b/) }
                 .sort_by(&:label)
  end

  # @rbs json: String
  # @rbs return: Array[App]
  def parse_apps(json)
    entries(json).group_by { it.dig('properties', 'application.name').to_s }
                 .reject { |name, _| name.empty? }
                 .map { |name, streams| app(name, streams) }
                 .sort_by { it.name.downcase }
  rescue JSON::ParserError
    []
  end

  # @rbs default_sink: String
  # @rbs default_source: String
  # @rbs sinks: String
  # @rbs sources: String
  # @rbs inputs: String
  # @rbs return: Snapshot?
  def snapshot(default_sink:, default_source:, sinks:, sources:, inputs:)
    Snapshot.new(
      sinks: parse_sinks(sinks, default_sink), sources: parse_sources(sources, default_source), apps: parse_apps(inputs)
    )
  rescue JSON::ParserError, KeyError
    nil
  end

  # @rbs app: App
  # @rbs return: String
  def app_glyph(app)
    key = [app.binary, app.name].map(&:downcase).find { APP_GLYPHS.key?(it) || BROWSERS.include?(it) }
    return GLYPHS.fetch(:app) unless key

    APP_GLYPHS.fetch(key, WEB_GLYPH)
  end

  # @rbs snapshot: Snapshot?
  # @rbs return: Device?
  def default_sink(snapshot)
    return nil unless snapshot

    snapshot.sinks.find(&:default) || snapshot.sinks.first
  end

  # @rbs sink: Device?
  # @rbs return: [String, String]
  def header_text(sink)
    return ['No output', 'No sound device found'] unless sink

    title = sink.nick || sink.label
    detail = sink.description.delete_prefix(title).strip
    [title, [detail, sink.mute ? 'Muted' : "#{sink.volume}%"].reject(&:empty?).join(' · ')]
  end

  # @rbs device: Device
  # @rbs return: String?
  def device_caption(device)
    return nil unless device.default

    device.mute ? 'In use · Muted' : 'In use'
  end

  # @rbs snapshot: Snapshot
  # @rbs return: Array[untyped]
  def signature(snapshot)
    devices = [snapshot.sinks, snapshot.sources].map { |list| list.map { [it.name, it.default, it.mute] } }
    devices + [snapshot.apps.map { [it.name, it.indices] }]
  end

  private

  # @rbs json: String
  # @rbs return: Array[Hash[String, untyped]]
  def entries(json) = JSON.parse(json)

  # @rbs name: String
  # @rbs streams: Array[Hash[String, untyped]]
  # @rbs return: App
  def app(name, streams)
    App.new(
      name:,
      binary: streams.fetch(0).dig('properties', 'application.process.binary').to_s,
      indices: streams.map { it.fetch('index') },
      volume: streams.map { volume_pct(it['volume']) }.max.to_i
    )
  end
end
