# frozen_string_literal: true

require 'test_helper'

describe Dotfiles::Menus::Media do
  let(:now) { Time.at(1_000_000) }

  def player(**overrides)
    Dotfiles::Menus::Media::Player.new(
      instance: 'spotify',
      name: 'spotify',
      status: 'Playing',
      title: 'Song',
      artist: 'Band',
      album: 'Record',
      art_url: '',
      length: 200.0,
      position: 50.0,
      shuffle: false,
      loop_status: 'None',
      shuffle_supported: true,
      loop_supported: true,
      fetched_at: Time.at(999_990),
      **overrides
    )
  end

  def line(*fields) = fields.join(Dotfiles::Menus::Media::SEP)

  describe '.parse_players' do
    it 'reads each player, playing first, with times in seconds' do
      output = [
        line('firefox.instance1', 'firefox', 'Paused', 'Clip', '', '', '', '', '', '', ''),
        line(*%w[spotify spotify Playing Song Band Record https://art 200000000 50000000 true Track]),
        line('', 'broken'), ''
      ].join("\n")
      expected = player(art_url: 'https://art', shuffle: true, loop_status: 'Track', fetched_at: now)

      assert_equal [expected, player(
        instance: 'firefox.instance1',
        name: 'firefox',
        status: 'Paused',
        title: 'Clip',
        artist: '',
        album: '',
        length: 0.0,
        position: 0.0,
        shuffle_supported: false,
        loop_status: '',
        loop_supported: false,
        fetched_at: now
      )],
                   Dotfiles::Menus::Media.parse_players(output, now)
    end
  end

  describe '.display_name' do
    it 'capitalises the player without its instance' do
      assert_equal 'Firefox', Dotfiles::Menus::Media.display_name('firefox.instance42')
    end
  end

  describe '.player_glyph' do
    it 'knows some players' do
      assert_equal "\u{F04C7}", Dotfiles::Menus::Media.player_glyph('spotify')
    end

    it 'shows a browser as the web' do
      assert_equal Dotfiles::Menus::Media::WEB_GLYPH, Dotfiles::Menus::Media.player_glyph('chromium.instance3')
    end

    it 'falls back to a music glyph' do
      assert_equal Dotfiles::Menus::Media::GLYPHS.fetch(:music), Dotfiles::Menus::Media.player_glyph('mpv')
    end
  end

  describe '.current' do
    it 'keeps the player chosen last time' do
      players = [player, player(instance: 'mpv')]

      assert_equal 'mpv', Dotfiles::Menus::Media.current(players, 'mpv').instance
    end

    it 'falls back to the first player' do
      assert_equal 'spotify', Dotfiles::Menus::Media.current([player], 'gone').instance
    end
  end

  describe '.position_now' do
    it 'moves a playing track on by the time since the fetch' do
      assert_in_delta 60.0, Dotfiles::Menus::Media.position_now(player, now)
    end

    it 'holds a paused track still' do
      assert_in_delta 50.0, Dotfiles::Menus::Media.position_now(player(status: 'Paused'), now)
    end

    it 'stops at the end of the track' do
      assert_in_delta 200.0, Dotfiles::Menus::Media.position_now(player(position: 199.0), now)
    end
  end

  describe '.clock' do
    it 'gives hours when there are any' do
      assert_equal '1:01:01', Dotfiles::Menus::Media.clock(3661.0)
    end

    it 'gives minutes and seconds' do
      assert_equal '3:05', Dotfiles::Menus::Media.clock(185.2)
    end
  end

  describe '.header_text' do
    it 'says when nothing is playing' do
      assert_equal ['Media', 'Nothing playing', ''], Dotfiles::Menus::Media.header_text(nil)
    end

    it 'gives the player and status, the track, and the artist and album' do
      assert_equal ['Spotify · Playing', 'Song', 'Band · Record'], Dotfiles::Menus::Media.header_text(player)
    end

    it 'names an untitled track after its player' do
      assert_equal ['Spotify · Playing', 'Spotify', ''],
                   Dotfiles::Menus::Media.header_text(player(title: '', artist: '', album: ''))
    end
  end

  describe '.art_path' do
    it 'decodes a local file' do
      assert_equal '/music/a b.jpg', Dotfiles::Menus::Media.art_path('file:///music/a%20b.jpg', '/art')
    end

    it 'names a download after its URL' do
      assert_equal "/art/#{Digest::SHA1.hexdigest('https://x/y')}",
                   Dotfiles::Menus::Media.art_path('https://x/y', '/art')
    end

    it 'has nowhere for anything else' do
      assert_nil Dotfiles::Menus::Media.art_path('', '/art')
    end
  end

  describe '.others_signature' do
    it 'lists the other players and their status' do
      players = [player, player(instance: 'mpv', status: 'Paused')]

      assert_equal [%w[mpv Paused]], Dotfiles::Menus::Media.others_signature(players, players.first)
    end
  end

  describe '.others' do
    it 'leaves out the current player' do
      assert_empty Dotfiles::Menus::Media.others([player], player)
    end
  end

  describe '.play_glyph' do
    it 'offers pause while playing' do
      assert_equal Dotfiles::Menus::Media::GLYPHS.fetch(:pause), Dotfiles::Menus::Media.play_glyph(player)
    end

    it 'offers play otherwise' do
      assert_equal Dotfiles::Menus::Media::GLYPHS.fetch(:play),
                   Dotfiles::Menus::Media.play_glyph(player(status: 'Paused'))
    end
  end

  describe '.repeat_glyph' do
    it 'shows repeat-once for a repeating track' do
      assert_equal Dotfiles::Menus::Media::GLYPHS.fetch(:repeat_once),
                   Dotfiles::Menus::Media.repeat_glyph(player(loop_status: 'Track'))
    end

    it 'shows repeat otherwise' do
      assert_equal Dotfiles::Menus::Media::GLYPHS.fetch(:repeat), Dotfiles::Menus::Media.repeat_glyph(player)
    end
  end

  describe '.repeating?' do
    it 'is on for a playlist loop' do
      assert Dotfiles::Menus::Media.repeating?(player(loop_status: 'Playlist'))
    end

    it 'is off for no loop' do
      refute Dotfiles::Menus::Media.repeating?(player)
    end
  end

  describe '.next_loop' do
    it 'steps through the loop modes' do
      assert_equal 'Playlist', Dotfiles::Menus::Media.next_loop(player)
    end

    it 'turns an unknown loop mode off' do
      assert_equal 'None', Dotfiles::Menus::Media.next_loop(player(loop_status: ''))
    end
  end
end
