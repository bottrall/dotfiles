# frozen_string_literal: true

require 'test_helper'
require 'support/hotglass_tokens'

describe Dotfiles::Hotglass::Outputs do
  let(:colors) { { accent: ['FF52AB', 1.0], text_primary: ['FFFFFF', 0.94], surface_window: ['000000', 0.78] } }

  describe '.colors_css' do
    it 'defines each token, then opaque fallbacks for the white-alpha ones' do
      expected = [
        "/* #{Dotfiles::Hotglass::HEADER} */", '',
        '@define-color accent #FF52AB;',
        '@define-color text-primary rgba(255, 255, 255, 0.94);',
        '@define-color surface-window rgba(0, 0, 0, 0.78);', '',
        '/* Opaque fallbacks: white-alpha tokens flattened over black. */',
        '@define-color text-primary-ink #F0F0F0;', ''
      ].join("\n")

      assert_equal expected, Dotfiles::Hotglass::Outputs.colors_css(colors)
    end
  end

  describe '.hyprland_lua' do
    it 'returns the token table Hyprland reads' do
      lua = Dotfiles::Hotglass::Outputs.hyprland_lua(HotglassTokens.tokens, colors)

      assert_includes lua, "  speed = { fast = 1.2, base = 2, exit = 1.5, slow = 3.2 },\n"
    end

    it 'gives the opacity of a faded window' do
      assert_includes Dotfiles::Hotglass::Outputs.hyprland_lua(HotglassTokens.tokens, colors), "  fade = 0.9,\n"
    end
  end

  describe '.lua_value' do
    it 'writes a hash as a table of fields' do
      assert_equal '{ size = 8 }', Dotfiles::Hotglass::Outputs.lua_value({ size: 8 })
    end

    it 'writes an array as a list' do
      assert_equal '{ 0.2, 0 }', Dotfiles::Hotglass::Outputs.lua_value([0.2, 0])
    end

    it 'quotes a string' do
      assert_equal '"rgba(FF52ABFF)"', Dotfiles::Hotglass::Outputs.lua_value('rgba(FF52ABFF)')
    end

    it 'writes a number in its shortest form' do
      assert_equal '0.5', Dotfiles::Hotglass::Outputs.lua_value(0.50)
    end
  end

  describe '.clipse_theme' do
    it 'paints the selection in the flattened accent' do
      assert_equal '#FF52AB', Dotfiles::Hotglass::Outputs.clipse_theme(HotglassTokens.colors).fetch('SelectedTitle')
    end
  end

  describe '.t3code_theme' do
    let(:theme) { Dotfiles::Hotglass::Outputs.t3code_theme(HotglassTokens.colors, 'a { color: red; }') }

    it 'gives each role its token flattened over black' do
      assert_equal '#ADADAD', theme.fetch(:colors).fetch(:textMuted)
    end

    it 'grounds a status in its own colour at the soft alpha' do
      assert_equal '#29110C', theme.fetch(:colors).fetch(:errorSurface)
    end

    it 'lightens a hovered button with the hover fill' do
      assert_equal '#C91C75', theme.fetch(:colors).fetch(:messageActionHover)
    end

    it 'carries the stylesheet' do
      assert_equal 'a { color: red; }', theme.fetch(:css)
    end
  end

  describe '.starship_block' do
    it 'writes the palette flattened over black' do
      assert_includes Dotfiles::Hotglass::Outputs.starship_block(HotglassTokens.colors), 'dim = "#ADADAD"'
    end
  end

  describe '.satty_block' do
    it 'lists the quick-select swatches in key order as RRGGBBAA' do
      expected = 'palette = ["#FF52ABFF", "#FF6A4DFF", "#FFC44DFF", "#3DE383FF", "#4FA8FFFF", "#FFFFFFFF", "#000000FF"]'

      assert Dotfiles::Hotglass::Outputs.satty_block(HotglassTokens.colors).end_with?(expected)
    end
  end

  describe '.design_table' do
    it 'tabulates each token with its CSS value' do
      assert_includes Dotfiles::Hotglass::Outputs.design_table(colors),
                      '| `text.primary` | `rgba(255, 255, 255, 0.94)` |'
    end
  end
end
