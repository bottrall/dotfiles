# frozen_string_literal: true

require 'test_helper'
require 'support/fake_open_rgb'

describe Dotfiles::CaseRgb::Request do
  describe '.update_mode' do
    it 'resends the mode with only its colour mode set to per-LED' do
      mode = Dotfiles::CaseRgb::Description.parse(
        FakeOpenRgb.description(name: 'board', modes: [['Static', 4]], colors: [0])
      ).modes.first
      body = [2].pack('l<') + FakeOpenRgb.mode('Static', 1)

      assert_equal Dotfiles::CaseRgb::Wire.u32(body.bytesize + 4) + body,
                   Dotfiles::CaseRgb::Request.update_mode(2, mode)
    end
  end

  describe '.update_leds' do
    it 'sets every LED to the colour, led by the size' do
      assert_equal [14, 2, 7, 7].pack('VvVV'), Dotfiles::CaseRgb::Request.update_leds(7, 2)
    end
  end
end
