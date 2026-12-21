# frozen_string_literal: true

require 'test_helper'

describe Dotfiles::Menus::Placement do
  let(:monitors) do
    [{ 'x' => 0, 'y' => 0, 'width' => 3840, 'height' => 2160, 'scale' => 2.0 },
     { 'x' => 1920, 'y' => 0, 'width' => 2560, 'height' => 1440, 'scale' => 1.0 }]
  end

  let(:screens) { monitors.map { Dotfiles::Menus::Placement.monitor(it) } }

  describe '.left_margin' do
    it 'centres the menu on the pointer' do
      assert_equal 820, Dotfiles::Menus::Placement.left_margin(1000, 1920, 360, 24)
    end

    it 'keeps the menu off the left edge' do
      assert_equal 24, Dotfiles::Menus::Placement.left_margin(10, 1920, 360, 24)
    end

    it 'keeps the menu off the right edge' do
      assert_equal 1536, Dotfiles::Menus::Placement.left_margin(1910, 1920, 360, 24)
    end

    it 'pins the menu to the left edge on a monitor too narrow for it' do
      assert_equal 24, Dotfiles::Menus::Placement.left_margin(100, 300, 360, 24)
    end
  end

  describe '.monitor' do
    it 'gives the monitor size in logical pixels' do
      expected = Dotfiles::Menus::Placement::Monitor.new(left: 0, top: 0, width: 1920, height: 1080)

      assert_equal expected, Dotfiles::Menus::Placement.monitor(monitors.first)
    end
  end

  describe '.monitor_at' do
    it 'finds the monitor holding a point' do
      found = Dotfiles::Menus::Placement.monitor_at(screens, 1920, 10)

      assert_equal 1920, found.left
    end

    it 'finds nothing outside every monitor' do
      assert_nil Dotfiles::Menus::Placement.monitor_at(screens, 10, 1500)
    end
  end

  describe '.pointer' do
    it 'gives the pointer on its own monitor, with that monitor width' do
      expected = Dotfiles::Menus::Placement::Pointer.new(left: 80, monitor_width: 2560)

      assert_equal expected, Dotfiles::Menus::Placement.pointer({ 'x' => 2000, 'y' => 5 }, monitors)
    end

    it 'gives nothing off every monitor' do
      assert_nil Dotfiles::Menus::Placement.pointer({ 'x' => 10, 'y' => 1500 }, monitors)
    end

    it 'gives nothing for an answer of the wrong shape' do
      assert_nil Dotfiles::Menus::Placement.pointer({ 'x' => 10 }, monitors)
    end
  end
end
