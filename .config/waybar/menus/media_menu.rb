# frozen_string_literal: true

require 'fileutils'

module MediaMenu
  extend self

  ART_DIR = File.expand_path('~/.cache/hotglass/art')
  ART_KEEP = 64
  ART_SIZE = 64
  GLYPHS = Dotfiles::Menus::Media::GLYPHS

  def fetch(&)
    MenuUI.run(['playerctl', '-a', 'metadata', '--format', Dotfiles::Menus::Media::FORMAT]) do |_ok, out|
      yield(Dotfiles::Menus::Media.parse_players(out, Time.now))
    end
  end

  def player_command(player, *) = MenuUI.spawn('playerctl', '-p', player.instance, *)

  def art_path(player) = player && Dotfiles::Menus::Media.art_path(player.art_url, ART_DIR)

  def prefetch_art(players, in_flight, &)
    players.map(&:art_url).uniq.each do |url|
      path = Dotfiles::Menus::Media.art_path(url, ART_DIR)
      next unless url.start_with?('http') && path && !File.exist?(path) && !in_flight.include?(url)

      in_flight << url
      FileUtils.mkdir_p(ART_DIR)
      download(url, path, in_flight, &)
    end
  end

  def download(url, path, in_flight)
    MenuUI.run(['curl', '-sfL', '--max-time', '10', '-o', "#{path}.part", url]) do |ok, _out|
      in_flight.delete(url)
      if ok && File.exist?("#{path}.part")
        File.rename("#{path}.part", path)
        prune_art
        yield
      else
        FileUtils.rm_f("#{path}.part")
      end
    end
  end

  def prune_art
    files = Dir[File.join(ART_DIR, '*')].reject { it.end_with?('.part') }
    files.sort_by { -File.mtime(it).to_f }.drop(ART_KEEP).each { File.delete(it) }
  end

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
    MenuUI.follow(['playerctl', '-a', '--follow', 'metadata', '--format', Dotfiles::Menus::Media::FOLLOW_FORMAT]) do
      refresh.call
    end
    refresh.call
  end

  def art_widget
    picture = Gtk::Image.new.tap { it.pixel_size = ART_SIZE }
    placeholder = MenuUI.label(GLYPHS.fetch(:music), 'art-placeholder', xalign: 0.5)
    stack = Gtk::Stack.new.tap do |art|
      art.add_css_class('header-art')
      art.set_size_request(ART_SIZE, ART_SIZE)
      art.valign = :center
      art.add_named(picture, 'art')
      art.add_named(placeholder, 'none')
    end
    shown = { path: nil }
    show = lambda do |path|
      next if path == shown[:path] && path

      if path && File.exist?(path)
        picture.file = path
        stack.visible_child_name = 'art'
        shown[:path] = path
      else
        stack.visible_child_name = 'none'
        shown[:path] = nil
      end
    end
    [stack, show]
  end

  def build(app, offset:, cache:, **)
    MenuUI.dropdown(app, width: 360, offset:).tap do |window|
      alive = true
      state = { seeked_at: Time.at(0), others: nil }
      player = -> { Dotfiles::Menus::Media.current(cache[:players] || [], cache[:selected]) }

      art, show_art = art_widget
      header, (overline, title, caption) = MenuUI.header('', '', '', leading: art)

      seek_command = MenuUI.coalesce(100) do |(chosen, value)|
        player_command(chosen, 'position', value.round(1).to_s)
      end
      elapsed = MenuUI.label('', 'caption').tap { it.hexpand = true }
      remaining = MenuUI.label('', 'caption', xalign: 1.0)
      seek = MenuUI.slider('seek', max: 1, step: 5) do |value|
        chosen = player.call
        next unless chosen

        state[:seeked_at] = Time.now
        seek_command.call([chosen, value])
        moved = chosen.with(position: value, fetched_at: Time.now)
        cache[:players] = cache[:players].map { it.equal?(chosen) ? moved : it }
      end
      seek_box = MenuUI.vbox(seek, MenuUI.hbox(elapsed, remaining, css: 'seek-times'), css: 'seek-box')

      act = ->(*args) { player.call&.then { player_command(it, *args) } }
      shuffle = MenuUI.icon_button(GLYPHS.fetch(:shuffle), 'minor') { act.call('shuffle', 'Toggle') }
      previous = MenuUI.icon_button(GLYPHS.fetch(:previous)) { act.call('previous') }
      play = MenuUI.icon_button(GLYPHS.fetch(:pause), 'play') { act.call('play-pause') }
      skip = MenuUI.icon_button(GLYPHS.fetch(:next)) { act.call('next') }
      repeat = MenuUI.icon_button(GLYPHS.fetch(:repeat), 'minor') do
        chosen = player.call
        act.call('loop', Dotfiles::Menus::Media.next_loop(chosen)) if chosen
      end
      transport = MenuUI.hbox(shuffle, previous, play, skip, repeat, css: 'transport')
      transport.homogeneous = true
      [shuffle, previous, play, skip, repeat].each { it.halign = :center }

      rows = {}
      others = MenuUI.list do |row|
        next unless rows[row]

        cache[:selected] = rows[row].instance
        cache[:on_change]&.call
      end
      others_box = MenuUI.vbox(MenuUI.separator, others)

      update_position = lambda do
        chosen = player.call
        next unless chosen&.length&.positive?

        position = Dotfiles::Menus::Media.position_now(chosen, Time.now)
        seek.set_range(0, chosen.length)
        seek.value = position if Time.now - state[:seeked_at] >= 1
        elapsed.text = Dotfiles::Menus::Media.clock(position)
        remaining.text = "−#{Dotfiles::Menus::Media.clock(chosen.length - position)}"
      end

      controls = lambda do |chosen|
        play.label = Dotfiles::Menus::Media.play_glyph(chosen)
        shuffle.sensitive = chosen.shuffle_supported
        repeat.sensitive = chosen.loop_supported
        chosen.shuffle ? shuffle.add_css_class('on') : shuffle.remove_css_class('on')
        Dotfiles::Menus::Media.repeating?(chosen) ? repeat.add_css_class('on') : repeat.remove_css_class('on')
        repeat.label = Dotfiles::Menus::Media.repeat_glyph(chosen)
      end

      render = lambda do
        players = cache[:players] || []
        chosen = player.call
        overline.text, title.text, caption.text = Dotfiles::Menus::Media.header_text(chosen)
        show_art.call(art_path(chosen))
        seek_box.visible = chosen&.length&.positive? || false
        transport.visible = !chosen.nil?
        controls.call(chosen) if chosen
        update_position.call

        signature = Dotfiles::Menus::Media.others_signature(players, chosen)
        others_box.visible = signature.any?
        next if signature == state[:others]

        state[:others] = signature
        rows.clear
        MenuUI.clear(others)
        Dotfiles::Menus::Media.others(players, chosen).each do |other|
          row = MenuUI.row(
            Dotfiles::Menus::Media.player_glyph(other.name),
            Dotfiles::Menus::Media.display_name(other.name),
            caption: other.status
          )
          rows[row] = other
          others.append(row)
        end
      end

      cache[:on_change] = -> { render.call if alive }
      window.signal_connect('destroy') do
        alive = false
        cache[:on_change] = nil
      end

      window.child = MenuUI.vbox(header, seek_box, transport, others_box)
      render.call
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
