# frozen_string_literal: true

require 'test_helper'

describe Dotfiles::Menus::Power do
  describe '.uptime' do
    it 'reads the seconds from /proc/uptime' do
      assert_in_delta 3725.5, Dotfiles::Menus::Power.uptime("3725.50 7000.00\n")
    end
  end

  describe '.uptime_text' do
    it 'gives minutes alone under an hour' do
      assert_equal 'Up 5 min', Dotfiles::Menus::Power.uptime_text(300.0)
    end

    it 'gives days and hours when it has them' do
      assert_equal 'Up 1 d 2 h 3 min', Dotfiles::Menus::Power.uptime_text(93_780.0)
    end
  end
end
