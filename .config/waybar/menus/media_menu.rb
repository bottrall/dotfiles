# frozen_string_literal: true

# Now Playing menu, backed by playerctl. Header: album art leading the
# overline (player · status), title (track) and caption (artist · album).
# Body: a seek line in the accent with elapsed and remaining time, then
# shuffle / previous / play-pause / next / repeat. Shuffle and repeat are
# tertiary when off and carry the bar's 16 x 2px accent mark when on. Other
# players, if any, are listed below a hairline; clicking one makes it the
# menu's player.
#
# No pop-in: the resident process follows playerctl, keeps the last snapshot
# in the shared cache and downloads each track's art when the track changes,
# so the menu opens already rendered. Position is extrapolated locally from
# the snapshot instead of polled.

require "digest"
require "fileutils"
require "uri"

module MediaMenu
  module_function

  SEP = "\u001F" # unit separator: can't appear in titles
  FIELDS = %i[instance name status title artist album art_url length position shuffle loop].freeze
  FORMAT = %w[playerInstance playerName status title artist album mpris:artUrl mpris:length position shuffle loop]
           .map { "{{#{it}}}" }.join(SEP)
  # Lines from --follow only signal "something changed"; a full fetch follows.
  FOLLOW_FORMAT = "{{playerInstance}}#{SEP}{{status}}#{SEP}{{title}}#{SEP}{{shuffle}}#{SEP}{{loop}}"
  ART_DIR = File.expand_path("~/.cache/hotglass/art")
  ART_KEEP = 64
  ART_SIZE = 64
  LOOP_NEXT = { "None" => "Playlist", "Playlist" => "Track", "Track" => "None" }.freeze
  STATUS_ORDER = { "Playing" => 0, "Paused" => 1 }.freeze

  GLYPHS = {
    previous: "\u{F04AE}", next: "\u{F04AD}", play: "\u{F040A}", pause: "\u{F03E4}",
    shuffle: "\u{F049F}", repeat: "\u{F0456}", repeat_once: "\u{F0458}", music: "\u{F075A}",
  }.freeze
  PLAYER_GLYPHS = { "spotify" => "\u{F04C7}", "firefox" => "\u{F0239}" }.freeze
  WEB_GLYPH = "\u{F059F}"
  BROWSERS = %w[zen chromium chrome brave vivaldi].freeze

  # ---- pure helpers ----------------------------------------------------

  # One entry per player, playing first. Times in seconds (playerctl reports
  # microseconds); fetched_at lets the position be extrapolated.
  def parse_players(output, fetched_at)
    output.to_s.lines.map { it.chomp.split(SEP, -1) }
          .select { it.size == FIELDS.size && !it[0].empty? }
          .map { FIELDS.zip(it).to_h }
          .map do |p|
            p.merge(length: p[:length].to_i / 1_000_000.0, position: p[:position].to_i / 1_000_000.0,
                    shuffle: p[:shuffle] == "true", shuffle_supported: !p[:shuffle].empty?,
                    loop_supported: !p[:loop].empty?, fetched_at:)
          end
          .sort_by { [STATUS_ORDER.fetch(it[:status], 2), it[:name]] }
  end

  def display_name(name) = name.to_s.split(".").first.to_s.capitalize

  def player_glyph(name)
    base = name.to_s.split(".").first.to_s
    PLAYER_GLYPHS.fetch(base) { BROWSERS.include?(base) ? WEB_GLYPH : GLYPHS[:music] }
  end

  # The menu's player: the one chosen last time if it's still around, else
  # whichever is playing, else the first.
  def current(players, selected)
    players.find { it[:instance] == selected } || players.first
  end

  def position_now(player, now)
    elapsed = player[:status] == "Playing" ? now - player[:fetched_at] : 0
    (player[:position] + elapsed).clamp(0.0, [player[:length], 0.0].max)
  end

  def clock(seconds)
    minutes, secs = seconds.round.divmod(60)
    hours, minutes = minutes.divmod(60)
    hours.positive? ? format("%d:%02d:%02d", hours, minutes, secs) : format("%d:%02d", minutes, secs)
  end

  def header_text(player)
    return ["Media", "Nothing playing", ""] unless player

    title = player[:title].empty? ? display_name(player[:name]) : player[:title]
    ["#{display_name(player[:name])} · #{player[:status]}", title,
     [player[:artist], player[:album]].reject(&:empty?).join(" · ")]
  end

  # Where a track's art is (or will be) on disk; nil if it has none.
  def art_path(url)
    return nil if url.to_s.empty?
    return URI.decode_www_form_component(url.delete_prefix("file://")) if url.start_with?("file://")
    return File.join(ART_DIR, Digest::SHA1.hexdigest(url)) if url.start_with?("http://", "https://")

    nil
  end

  # What the player rows show; the list is rebuilt only when this changes.
  def others_signature(players, current) = players.reject { it.equal?(current) }.map { [it[:instance], it[:status]] }

  # ---- effects ---------------------------------------------------------

  def fetch(&on_done)
    MenuUI.run(["playerctl", "-a", "metadata", "--format", FORMAT]) do |_ok, out|
      on_done.call(parse_players(out, Time.now))
    end
  end

  def player_command(player, *args) = MenuUI.spawn("playerctl", "-p", player[:instance], *args)

  # Download art for any track that doesn't have it on disk yet.
  def prefetch_art(players, in_flight, &on_saved)
    players.map { it[:art_url] }.uniq.each do |url|
      path = art_path(url)
      next unless url.start_with?("http") && path && !File.exist?(path) && !in_flight.include?(url)

      in_flight << url
      FileUtils.mkdir_p(ART_DIR)
      MenuUI.run(["curl", "-sfL", "--max-time", "10", "-o", "#{path}.part", url]) do |ok, _out|
        in_flight.delete(url)
        if ok && File.exist?("#{path}.part")
          File.rename("#{path}.part", path)
          prune_art
          on_saved.call
        else
          FileUtils.rm_f("#{path}.part")
        end
      end
    end
  end

  def prune_art
    Dir[File.join(ART_DIR, "*")].reject { it.end_with?(".part") }
                                .sort_by { -File.mtime(it).to_f }.drop(ART_KEEP).each { File.delete(it) }
  end

  # Keep cache[:players] current for the life of the menus process.
  # cache[:on_change], when set by an open menu, is called after each update.
  def watch(cache)
    in_flight = []
    notify = -> { cache[:on_change]&.call }
    refresh = MenuUI.debounce(150) do
      fetch do |players|
        cache[:players] = players
        prefetch_art(players, in_flight) { notify.call }
        notify.call
      end
    end
    MenuUI.follow(["playerctl", "-a", "--follow", "metadata", "--format", FOLLOW_FORMAT]) { refresh.call }
    refresh.call
  end

  # ---- UI --------------------------------------------------------------

  # Album art at a fixed 64px square (a GTK4 Image always draws at its pixel
  # size, whatever the file's), or a music glyph when there's none.
  def art_widget
    picture = Gtk::Image.new.tap { it.pixel_size = ART_SIZE }
    placeholder = MenuUI.label(GLYPHS[:music], "art-placeholder", xalign: 0.5)
    stack = Gtk::Stack.new.tap do |s|
      s.add_css_class("header-art")
      s.set_size_request(ART_SIZE, ART_SIZE)
      s.valign = :center
      s.add_named(picture, "art")
      s.add_named(placeholder, "none")
    end
    shown = { path: nil }
    show = lambda do |path|
      next if path == shown[:path] && path

      if path && File.exist?(path)
        picture.file = path
        stack.visible_child_name = "art"
        shown[:path] = path
      else
        stack.visible_child_name = "none"
        shown[:path] = nil
      end
    end
    [stack, show]
  end

  def build(app, offset:, cache:, **)
    MenuUI.dropdown(app, width: 360, offset:).tap do |window|
      alive = true
      state = { seeked_at: Time.at(0), others: nil }
      player = -> { current(cache[:players] || [], cache[:selected]) }

      art, show_art = art_widget
      header, (overline, title, caption) = MenuUI.header("", "", "", leading: art)

      seek_command = MenuUI.coalesce(100) { |(p, value)| player_command(p, "position", value.round(1).to_s) }
      elapsed = MenuUI.label("", "caption").tap { it.hexpand = true }
      remaining = MenuUI.label("", "caption", xalign: 1.0)
      seek = MenuUI.slider("seek", max: 1, step: 5) do |value|
        p = player.call
        next unless p

        state[:seeked_at] = Time.now
        seek_command.call([p, value])
        cache[:players] = cache[:players].map { it.equal?(p) ? p.merge(position: value, fetched_at: Time.now) : it }
      end
      seek_box = MenuUI.vbox(seek, MenuUI.hbox(elapsed, remaining, css: "seek-times"), css: "seek-box")

      act = ->(*args) { player.call&.then { player_command(it, *args) } }
      shuffle = MenuUI.icon_button(GLYPHS[:shuffle], "minor") { act.call("shuffle", "Toggle") }
      previous = MenuUI.icon_button(GLYPHS[:previous]) { act.call("previous") }
      play = MenuUI.icon_button(GLYPHS[:pause], "play") { act.call("play-pause") }
      nxt = MenuUI.icon_button(GLYPHS[:next]) { act.call("next") }
      repeat = MenuUI.icon_button(GLYPHS[:repeat], "minor") do
        p = player.call
        act.call("loop", LOOP_NEXT.fetch(p[:loop], "None")) if p
      end
      transport = MenuUI.hbox(shuffle, previous, play, nxt, repeat, css: "transport")
      transport.homogeneous = true
      [shuffle, previous, play, nxt, repeat].each { it.halign = :center }

      rows = {}
      others = MenuUI.list do |row|
        next unless rows[row]

        cache[:selected] = rows[row][:instance]
        cache[:on_change]&.call
      end
      others_box = MenuUI.vbox(MenuUI.separator, others)

      update_position = lambda do
        p = player.call
        next unless p && p[:length].positive?

        pos = position_now(p, Time.now)
        seek.set_range(0, p[:length])
        seek.value = pos if Time.now - state[:seeked_at] >= 1 # not while the user drags
        elapsed.text = clock(pos)
        remaining.text = "−#{clock(p[:length] - pos)}"
      end

      render = lambda do
        players = cache[:players] || []
        p = player.call
        overline.text, title.text, caption.text = header_text(p)
        show_art.call(p && art_path(p[:art_url]))
        seek_box.visible = !p.nil? && p[:length].positive?
        transport.visible = !p.nil?
        if p
          play.label = p[:status] == "Playing" ? GLYPHS[:pause] : GLYPHS[:play]
          shuffle.sensitive = p[:shuffle_supported]
          repeat.sensitive = p[:loop_supported]
          p[:shuffle] ? shuffle.add_css_class("on") : shuffle.remove_css_class("on")
          p[:loop] == "None" || p[:loop].empty? ? repeat.remove_css_class("on") : repeat.add_css_class("on")
          repeat.label = p[:loop] == "Track" ? GLYPHS[:repeat_once] : GLYPHS[:repeat]
        end
        update_position.call

        signature = others_signature(players, p)
        others_box.visible = signature.any?
        next if signature == state[:others]

        state[:others] = signature
        rows.clear
        while (child = others.first_child)
          others.remove(child)
        end
        players.reject { it.equal?(p) }.each do |other|
          row = MenuUI.row(player_glyph(other[:name]), display_name(other[:name]), caption: other[:status])
          rows[row] = other
          others.append(row)
        end
      end

      cache[:on_change] = -> { render.call if alive }
      window.signal_connect("destroy") do
        alive = false
        cache[:on_change] = nil
      end

      window.child = MenuUI.vbox(header, seek_box, transport, others_box)
      render.call
      # A fresh snapshot on open re-syncs the extrapolated position.
      fetch do |players|
        cache[:players] = players
        render.call if alive
      end
      GLib::Timeout.add(500) do
        update_position.call if alive
        alive
      end
    end
  end
end
