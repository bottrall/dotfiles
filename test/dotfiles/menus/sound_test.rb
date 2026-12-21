# frozen_string_literal: true

require 'test_helper'
require 'json'

describe Dotfiles::Menus::Sound do
  def entry(name, description: 'Speakers Analog Stereo', volume: 32_768, mute: false, nick: nil)
    { 'name' => name, 'description' => description, 'mute' => mute,
      'properties' => nick ? { 'device.nick' => nick } : {},
      'volume' => { 'front-left' => { 'value' => volume }, 'front-right' => { 'value' => volume } } }
  end

  def stream(index, name, binary: name.downcase, volume: 65_536)
    { 'index' => index, 'volume' => { 'mono' => { 'value' => volume } },
      'properties' => { 'application.name' => name, 'application.process.binary' => binary } }
  end

  def device(**overrides)
    Dotfiles::Menus::Sound::Device.new(
      name: 'sink',
      nick: nil,
      description: 'Speakers Analog Stereo',
      label: 'Speakers',
      volume: 50,
      mute: false,
      default: true,
      **overrides
    )
  end

  def app(name, binary)
    Dotfiles::Menus::Sound::App.new(name:, binary:, indices: [1], volume: 100)
  end

  def sound_snapshot(sinks)
    Dotfiles::Menus::Sound::Snapshot.new(sinks:, sources: [], apps: [])
  end

  describe '.volume_pct' do
    it 'averages the channels as a percentage' do
      volume = { 'left' => { 'value' => 65_536 }, 'right' => { 'value' => 32_768 } }

      assert_equal 75, Dotfiles::Menus::Sound.volume_pct(volume)
    end

    it 'is zero with no channels' do
      assert_equal 0, Dotfiles::Menus::Sound.volume_pct(nil)
    end
  end

  describe '.short_label' do
    it 'drops a generic profile suffix' do
      assert_equal 'Speakers', Dotfiles::Menus::Sound.short_label('Speakers Analog Stereo')
    end
  end

  describe '.device' do
    it 'reads a pactl entry' do
      expected = device(name: 'sink', nick: 'Desk', mute: true)

      assert_equal expected, Dotfiles::Menus::Sound.device(entry('sink', nick: 'Desk', mute: true), 'sink')
    end
  end

  describe '.parse_sinks' do
    it 'sorts outputs by label' do
      json = JSON.generate([entry('b', description: 'Zed'), entry('a', description: 'Amp')])

      assert_equal %w[Amp Zed], Dotfiles::Menus::Sound.parse_sinks(json, 'a').map(&:label)
    end
  end

  describe '.parse_sources' do
    it 'drops monitors of outputs and hardware monitors' do
      json = JSON.generate([entry('mic'), entry('sink.monitor'), entry('loop', description: 'Monitor of Line')])

      assert_equal ['mic'], Dotfiles::Menus::Sound.parse_sources(json, 'mic').map(&:name)
    end
  end

  describe '.parse_apps' do
    it 'groups streams by app, loudest stream first' do
      json = JSON.generate([stream(1, 'Spotify', volume: 32_768), stream(2, 'Spotify'), stream(3, '')])

      assert_equal [Dotfiles::Menus::Sound::App.new(name: 'Spotify', binary: 'spotify', indices: [1, 2], volume: 100)],
                   Dotfiles::Menus::Sound.parse_apps(json)
    end

    it 'gives no apps for output it cannot read' do
      assert_empty Dotfiles::Menus::Sound.parse_apps('not json')
    end
  end

  describe '.snapshot' do
    it 'gathers the devices and apps' do
      result = Dotfiles::Menus::Sound.snapshot(
        default_sink: 'sink',
        default_source: 'mic',
        sinks: JSON.generate([entry('sink')]),
        sources: JSON.generate([entry('mic')]),
        inputs: '[]'
      )

      assert_equal [['sink'], ['mic'], []], [result.sinks.map(&:name), result.sources.map(&:name), result.apps]
    end

    it 'gives nothing while pactl is unavailable' do
      assert_nil Dotfiles::Menus::Sound.snapshot(
        default_sink: '',
        default_source: '',
        sinks: '',
        sources: '[]',
        inputs: '[]'
      )
    end
  end

  describe '.app_glyph' do
    it 'falls back to a generic glyph' do
      assert_equal Dotfiles::Menus::Sound::GLYPHS.fetch(:app), Dotfiles::Menus::Sound.app_glyph(app('mpv', 'mpv'))
    end

    it 'knows some apps' do
      assert_equal "\u{F04C7}", Dotfiles::Menus::Sound.app_glyph(app('Spotify', 'spotify'))
    end

    it 'shows a browser as the web' do
      assert_equal Dotfiles::Menus::Sound::WEB_GLYPH, Dotfiles::Menus::Sound.app_glyph(app('Zen', 'zen-bin'))
    end
  end

  describe '.default_sink' do
    it 'is nothing before the first fetch' do
      assert_nil Dotfiles::Menus::Sound.default_sink(nil)
    end

    it 'is the default output' do
      sinks = [device(name: 'a', default: false), device(name: 'b')]

      assert_equal 'b', Dotfiles::Menus::Sound.default_sink(sound_snapshot(sinks)).name
    end

    it 'falls back to the first output' do
      sinks = [device(name: 'a', default: false)]

      assert_equal 'a', Dotfiles::Menus::Sound.default_sink(sound_snapshot(sinks)).name
    end
  end

  describe '.header_text' do
    it 'says when there is no output' do
      assert_equal ['No output', 'No sound device found'], Dotfiles::Menus::Sound.header_text(nil)
    end

    it 'gives the short name, then the port and level' do
      assert_equal ['Speakers', 'Analog Stereo · 50%'], Dotfiles::Menus::Sound.header_text(device)
    end

    it 'prefers the device nick and says when muted' do
      sink = device(nick: 'Desk', description: 'Desk', mute: true)

      assert_equal %w[Desk Muted], Dotfiles::Menus::Sound.header_text(sink)
    end
  end

  describe '.device_caption' do
    it 'leaves other devices bare' do
      assert_nil Dotfiles::Menus::Sound.device_caption(device(default: false))
    end

    it 'marks the device in use' do
      assert_equal 'In use', Dotfiles::Menus::Sound.device_caption(device)
    end

    it 'marks the device in use and muted' do
      assert_equal 'In use · Muted', Dotfiles::Menus::Sound.device_caption(device(mute: true))
    end
  end

  describe '.signature' do
    it 'ignores levels' do
      assert_equal Dotfiles::Menus::Sound.signature(sound_snapshot([device(volume: 10)])),
                   Dotfiles::Menus::Sound.signature(sound_snapshot([device(volume: 90)]))
    end
  end
end
