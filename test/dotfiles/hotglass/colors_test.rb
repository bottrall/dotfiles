# frozen_string_literal: true

require 'test_helper'
require 'support/hotglass_tokens'

describe Dotfiles::Hotglass::Colors do
  describe '.table' do
    it 'names every colour token in a fixed order' do
      expected = %w[
        accent accent_deep accent_soft red yellow green blue white ink text_primary text_secondary text_tertiary
        fill_subtle fill_hover fill_active fill_control edge_hairline edge_default edge_strong edge_highlight
        surface_window raise_1 raise_2 raise_3
      ].map(&:to_sym)

      assert_equal expected, HotglassTokens.colors.keys
    end

    it 'gives alpha tokens their base colour and alpha' do
      assert_equal ['FFFFFF', 0.68], HotglassTokens.colors.fetch(:text_secondary)
    end

    it 'flattens raised surfaces over black' do
      assert_equal ['0D0D0D', 1.0], HotglassTokens.colors.values.last
    end
  end

  describe '.css' do
    it 'writes an opaque colour as hex' do
      assert_equal '#FF52AB', Dotfiles::Hotglass::Colors.css(['FF52AB', 1.0])
    end

    it 'writes a translucent colour as rgba' do
      assert_equal 'rgba(255, 255, 255, 0.68)', Dotfiles::Hotglass::Colors.css(['FFFFFF', 0.68])
    end
  end

  describe '.hexa' do
    it 'appends the alpha as a hex byte' do
      assert_equal 'FFFFFFAD', Dotfiles::Hotglass::Colors.hexa(['FFFFFF', 0.68])
    end
  end

  describe '.flat' do
    it 'flattens a translucent colour over black' do
      assert_equal 'ADADAD', Dotfiles::Hotglass::Colors.flat(['FFFFFF', 0.68])
    end
  end
end
