# frozen_string_literal: true

require 'test_helper'
require 'support/fake_open_rgb'

describe Dotfiles::CaseRgb::Session do
  def board(color_mode: 4, colors: [0, 0], name: 'MSI PRO B650M-P', modes: nil)
    FakeOpenRgb.description(name:, modes: modes || [['Direct', 1], ['Static', color_mode]], colors:, active_mode: 1)
  end

  let(:pink) { Dotfiles::CaseRgb::Wire.color('FF0080') }

  describe '.apply' do
    it 'raises when the server closes the connection' do
      assert_raises_with_message(EOFError, 'server closed the connection') do
        Dotfiles::CaseRgb::Session.apply(FakeOpenRgb.new(before: [board], silent: true), pink)
      end
    end

    it 'reports a board the server does not have' do
      server = FakeOpenRgb.new(before: [board(name: 'keyboard')])

      assert_equal [:error, 'no MSI PRO B650M-P among 1 controllers'], Dotfiles::CaseRgb::Session.apply(server, pink)
    end

    it 'sets the board to the colour and reads it back' do
      server = FakeOpenRgb.new(
        before: [board(name: 'keyboard'), board],
        after: [board,
                board(color_mode: 1, colors: [pink, pink])]
      )

      assert_equal [:ok, 'MSI PRO B650M-P: Static FF0080'], Dotfiles::CaseRgb::Session.apply(server, pink)
    end

    it 'reports a board with no Static mode' do
      server = FakeOpenRgb.new(before: [board(modes: [['Direct', 1]])])

      assert_equal [:error, 'MSI PRO B650M-P has no Static mode'], Dotfiles::CaseRgb::Session.apply(server, pink)
    end

    it 'reports what the server kept when the update did not take' do
      server = FakeOpenRgb.new(before: [board])

      assert_equal [:error, 'Static colour mode is 4, not per-LED'], Dotfiles::CaseRgb::Session.apply(server, pink)
    end
  end

  describe '.fetch' do
    it 'asks for the controller at the protocol version it speaks' do
      server = FakeOpenRgb.new(before: [board])
      Dotfiles::CaseRgb::Session.fetch(server, 0)

      assert_equal Dotfiles::CaseRgb::Wire.packet(1, payload: Dotfiles::CaseRgb::Wire.u32(3)), server.written.last
    end
  end
end
