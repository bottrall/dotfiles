# frozen_string_literal: true

require 'test_helper'
require 'support/fake_open_rgb'

describe Dotfiles::CaseRgb::Description do
  let(:controller) do
    Dotfiles::CaseRgb::Description.parse(
      FakeOpenRgb.description(
        name: 'MSI board',
        modes: [['Direct', 1], ['Static', 4]],
        colors: [1, 2, 3],
        active_mode: 1
      )
    )
  end

  describe '.parse' do
    it 'reads the controller name' do
      assert_equal 'MSI board', controller.name
    end

    it 'reads the active mode' do
      assert_equal 1, controller.active_mode
    end

    it 'reads each mode and its colour mode' do
      assert_equal([['Direct', 1], ['Static', 4]], controller.modes.map { [it.name, it.color_mode] })
    end

    it 'keeps each mode as raw bytes' do
      assert_equal FakeOpenRgb.mode('Static', 4), controller.modes.last.raw
    end

    it 'records where the colour mode sits in the raw bytes' do
      assert_equal 9 + 44, controller.modes.last.color_mode_at
    end

    it 'reads the LED colours past the zones and LEDs' do
      assert_equal [1, 2, 3], controller.colors
    end
  end
end
