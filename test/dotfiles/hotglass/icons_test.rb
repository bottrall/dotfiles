# frozen_string_literal: true

require 'test_helper'
require 'support/hotglass_tokens'

describe Dotfiles::Hotglass::Icons do
  let(:theme) { Dotfiles::Hotglass::Icons.theme(HotglassTokens.colors) }

  describe '.theme' do
    it 'shadows every place and mimetype Adwaita ships, plus the index' do
      assert_equal 41, theme.size
    end

    it 'draws a plain folder as the tile and its accent tab' do
      expected = <<~SVG
        <!-- #{Dotfiles::Hotglass::HEADER} -->
        <svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 64 64">
          <rect x="6.5" y="13" width="19" height="7.5" fill="#FF52AB"/>
          <rect x="8" y="22" width="48" height="28" fill="rgba(255, 255, 255, 0.12)" stroke="rgba(255, 255, 255, 0.46)" stroke-width="3"/>

        </svg>
      SVG

      assert_equal expected, theme.fetch('scalable/places/folder.svg')
    end

    it 'puts a file family glyph on its page' do
      glyph = %(  <path d="M24 46 v-9 M32 46 v-15 M40 46 v-11" fill="none" ) +
              %(stroke="rgba(255, 255, 255, 0.68)" stroke-width="4"/>\n)

      assert_includes theme.fetch('scalable/mimetypes/audio-x-generic.svg'), glyph
    end
  end
end
