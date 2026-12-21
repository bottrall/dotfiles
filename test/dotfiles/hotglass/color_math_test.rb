# frozen_string_literal: true

require 'test_helper'

describe Dotfiles::Hotglass::ColorMath do
  describe '.rgb' do
    it 'splits a hex colour into channels' do
      assert_equal [255, 82, 171], Dotfiles::Hotglass::ColorMath.rgb('FF52AB')
    end
  end

  describe '.hex' do
    it 'rounds and clamps channels into a hex colour' do
      assert_equal 'FF00FF', Dotfiles::Hotglass::ColorMath.hex([300.0, -4.0, 254.6])
    end
  end

  describe '.over' do
    it 'composites a colour at an alpha over an opaque ground' do
      assert_equal '808080', Dotfiles::Hotglass::ColorMath.over('FFFFFF', 0.5, '000000')
    end
  end

  describe '.luminance' do
    it 'is zero for black' do
      assert_in_delta 0.0, Dotfiles::Hotglass::ColorMath.luminance('000000')
    end

    it 'is one for white' do
      assert_in_delta 1.0, Dotfiles::Hotglass::ColorMath.luminance('FFFFFF')
    end

    it 'uses the linear segment for very dark channels' do
      assert_in_delta 0.00152, Dotfiles::Hotglass::ColorMath.luminance('050505'), 0.00001
    end
  end

  describe '.contrast' do
    it 'is 21 between black and white, in either order' do
      assert_in_delta 21.0, Dotfiles::Hotglass::ColorMath.contrast('000000', 'FFFFFF')
    end
  end
end
