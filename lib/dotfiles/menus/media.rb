# frozen_string_literal: true

require 'digest'
require 'uri'

module Dotfiles::Menus::Media
  SEP = "\u001F" #: String
  FIELDS = %w[
    playerInstance playerName status title artist album mpris:artUrl mpris:length position shuffle loop
  ].freeze #: Array[String]
  FORMAT = FIELDS.map { "{{#{it}}}" }.join(SEP).freeze #: String
  FOLLOW_FORMAT = %w[playerInstance status title shuffle loop].map { "{{#{it}}}" }.join(SEP).freeze #: String
  LOOP_NEXT = { 'None' => 'Playlist', 'Playlist' => 'Track', 'Track' => 'None' }.freeze #: Hash[String, String]
  STATUS_ORDER = { 'Playing' => 0, 'Paused' => 1 }.freeze #: Hash[String, Integer]
  GLYPHS = {
    previous: "\u{F04AE}", next: "\u{F04AD}", play: "\u{F040A}", pause: "\u{F03E4}",
    shuffle: "\u{F049F}", repeat: "\u{F0456}", repeat_once: "\u{F0458}", music: "\u{F075A}"
  }.freeze #: Hash[Symbol, String]
  PLAYER_GLYPHS = { 'spotify' => "\u{F04C7}", 'firefox' => "\u{F0239}" }.freeze #: Hash[String, String]
  WEB_GLYPH = "\u{F059F}" #: String
  BROWSERS = %w[zen chromium chrome brave vivaldi].freeze #: Array[String]

  Player = Data.define(
    :instance, #: String
    :name, #: String
    :status, #: String
    :title, #: String
    :artist, #: String
    :album, #: String
    :art_url, #: String
    :length, #: Float
    :position, #: Float
    :shuffle, #: bool
    :loop_status, #: String
    :shuffle_supported, #: bool
    :loop_supported, #: bool
    :fetched_at #: Time
  )

  extend self

  # @rbs output: String
  # @rbs fetched_at: Time
  # @rbs return: Array[Player]
  def parse_players(output, fetched_at)
    output.lines.map { it.chomp.split(SEP, -1) }
          .select { it.size == FIELDS.size && !it.fetch(0).empty? }
          .map { player(it, fetched_at) }
          .sort_by { [STATUS_ORDER.fetch(it.status, 2), it.name] }
  end

  # @rbs name: String
  # @rbs return: String
  def display_name(name) = name.split('.').first.to_s.capitalize

  # @rbs name: String
  # @rbs return: String
  def player_glyph(name)
    base = name.split('.').first.to_s
    PLAYER_GLYPHS.fetch(base) { BROWSERS.include?(base) ? WEB_GLYPH : GLYPHS.fetch(:music) }
  end

  # @rbs players: Array[Player]
  # @rbs selected: String?
  # @rbs return: Player?
  def current(players, selected) = players.find { it.instance == selected } || players.first

  # @rbs player: Player
  # @rbs now: Time
  # @rbs return: Float
  def position_now(player, now)
    elapsed = player.status == 'Playing' ? now - player.fetched_at : 0.0
    (player.position + elapsed).clamp(0.0, [player.length, 0.0].max)
  end

  # @rbs seconds: Float
  # @rbs return: String
  def clock(seconds)
    minutes, secs = seconds.round.divmod(60)
    hours, minutes = minutes.divmod(60)
    return format('%<hours>d:%<minutes>02d:%<secs>02d', hours:, minutes:, secs:) if hours.positive?

    format('%<minutes>d:%<secs>02d', minutes:, secs:)
  end

  # @rbs player: Player?
  # @rbs return: [String, String, String]
  def header_text(player)
    return ['Media', 'Nothing playing', ''] unless player

    title = player.title.empty? ? display_name(player.name) : player.title
    ["#{display_name(player.name)} · #{player.status}", title,
     [player.artist, player.album].reject(&:empty?).join(' · ')]
  end

  # @rbs url: String
  # @rbs art_dir: String
  # @rbs return: String?
  def art_path(url, art_dir)
    return URI.decode_www_form_component(url.delete_prefix('file://')) if url.start_with?('file://')
    return File.join(art_dir, Digest::SHA1.hexdigest(url)) if url.start_with?('http://', 'https://')

    nil
  end

  # @rbs players: Array[Player]
  # @rbs current: Player?
  # @rbs return: Array[[String, String]]
  def others_signature(players, current) = others(players, current).map { [it.instance, it.status] }

  # @rbs players: Array[Player]
  # @rbs current: Player?
  # @rbs return: Array[Player]
  def others(players, current) = players.reject { it == current }

  # @rbs player: Player
  # @rbs return: String
  def play_glyph(player) = GLYPHS.fetch(player.status == 'Playing' ? :pause : :play)

  # @rbs player: Player
  # @rbs return: String
  def repeat_glyph(player) = GLYPHS.fetch(player.loop_status == 'Track' ? :repeat_once : :repeat)

  # @rbs player: Player
  # @rbs return: bool
  def repeating?(player) = !['None', ''].include?(player.loop_status)

  # @rbs player: Player
  # @rbs return: String
  def next_loop(player) = LOOP_NEXT.fetch(player.loop_status, 'None')

  private

  # @rbs fields: Array[String]
  # @rbs fetched_at: Time
  # @rbs return: Player
  def player(fields, fetched_at)
    instance, name, status, title, artist, album, art_url, length, position, shuffle, loop_status =
      fields #: [String, String, String, String, String, String, String, String, String, String, String]
    Player.new(
      instance:,
      name:,
      status:,
      title:,
      artist:,
      album:,
      art_url:,
      length: length.to_i / 1_000_000.0,
      position: position.to_i / 1_000_000.0,
      shuffle: shuffle == 'true',
      loop_status:,
      shuffle_supported: !shuffle.empty?,
      loop_supported: !loop_status.empty?,
      fetched_at:
    )
  end
end
