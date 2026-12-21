# frozen_string_literal: true

require 'test_helper'
require 'stringio'
require 'support/fake_open_rgb'

describe Dotfiles::CaseRgb do
  def controller(active_mode: 0, color_mode: 1, colors: [7])
    modes = [['Static', color_mode], ['Direct', 1]].map do |name, mode|
      Dotfiles::CaseRgb::Mode.new(name:, raw: '', color_mode: mode, color_mode_at: 0)
    end
    Dotfiles::CaseRgb::Controller.new(name: 'board', active_mode:, modes:, colors:)
  end

  def outcomes(*results)
    queue = results.dup
    -> { queue.size > 1 ? queue.shift : queue.first }
  end

  def board(color_mode:, colors:)
    FakeOpenRgb.description(name: 'MSI PRO B650M-P', modes: [['Static', color_mode]], colors:)
  end

  def server(works:)
    pink = Dotfiles::CaseRgb::Wire.color('FF0080')
    FakeOpenRgb.new(
      before: [board(color_mode: 4, colors: [0])],
      after: [board(color_mode: works ? 1 : 4, colors: [pink])]
    )
  end

  def connecting(*servers)
    queue = servers.dup
    ->(&use) { use.call(queue.size > 1 ? queue.shift : queue.first) }
  end

  def run_main(argv, connect:, restart: -> {}, stdout: StringIO.new, stderr: StringIO.new)
    Dotfiles::CaseRgb.main(argv, connect:, restart:, sleeper: ->(_) {}, stdout:, stderr:)
  end

  describe '.verify' do
    it 'names the mode a board is in instead' do
      assert_equal [:error, 'active mode is Direct'], Dotfiles::CaseRgb.verify(controller(active_mode: 1), 0, 7)
    end

    it 'copes with an active mode the board does not list' do
      assert_equal [:error, 'active mode is '], Dotfiles::CaseRgb.verify(controller(active_mode: 9), 0, 7)
    end

    it 'fails Static in another colour mode' do
      assert_equal [:error, 'Static colour mode is 4, not per-LED'],
                   Dotfiles::CaseRgb.verify(controller(color_mode: 4), 0, 7)
    end

    it 'fails LEDs at another colour' do
      assert_equal [:error, 'LEDs are ["070000", "080000"]'], Dotfiles::CaseRgb.verify(controller(colors: [7, 8]), 0, 7)
    end

    it 'passes a board in per-LED Static at the colour' do
      assert_equal [:ok, 'board: Static 070000'], Dotfiles::CaseRgb.verify(controller, 0, 7)
    end
  end

  describe '.retrying' do
    it 'returns the first success' do
      attempt = outcomes([:error, 'a'], [:ok, 'b'], [:error, 'c'])

      assert_equal [:ok, 'b'], Dotfiles::CaseRgb.retrying(attempt, tries: 5, pause: 0.5, sleeper: ->(_) {})
    end

    it 'pauses between tries only' do
      pauses = []
      attempt = outcomes([:error, 'a'], [:error, 'b'], [:ok, 'c'])
      Dotfiles::CaseRgb.retrying(attempt, tries: 5, pause: 0.5, sleeper: ->(pause) { pauses << pause })

      assert_equal [0.5, 0.5], pauses
    end

    it 'gives the last failure once out of tries' do
      attempt = outcomes([:error, 'a'], [:error, 'b'], [:error, 'c'])

      assert_equal [:error, 'b'], Dotfiles::CaseRgb.retrying(attempt, tries: 2, pause: 0.5, sleeper: ->(_) {})
    end
  end

  describe '.main' do
    it 'refuses anything but a hex colour' do
      assert_equal 2, run_main(['pink'], connect: connecting(server(works: true)))
    end

    it 'shows the usage' do
      stderr = StringIO.new
      run_main([], connect: connecting(server(works: true)), stderr:)

      assert_equal "usage: case_rgb.rb RRGGBB\n", stderr.string
    end

    it 'takes a colour with a leading hash' do
      assert_equal 0, run_main(['#FF0080'], connect: connecting(server(works: true)))
    end

    it 'reports what it set' do
      stdout = StringIO.new
      run_main(['FF0080'], connect: connecting(server(works: true)), stdout:)

      assert_equal "case-rgb: MSI PRO B650M-P: Static FF0080\n", stdout.string
    end

    it 'leaves a working server alone' do
      restarts = []
      run_main(['FF0080'], connect: connecting(server(works: true)), restart: -> { restarts << true })

      assert_empty restarts
    end

    it 'restarts a server that did not take the colour' do
      restarts = []
      run_main(
        ['FF0080'],
        connect: connecting(server(works: false), server(works: true)),
        restart: lambda {
          restarts << true
        }
      )

      assert_equal [true], restarts
    end

    it 'succeeds once the restarted server takes it' do
      assert_equal 0, run_main(['FF0080'], connect: connecting(server(works: false), server(works: true)))
    end

    it 'fails when the restarted server never takes it' do
      assert_equal 1, run_main(['FF0080'], connect: connecting(server(works: false)))
    end

    it 'reports an unreachable server' do
      stderr = StringIO.new
      refusing = ->(&_use) { raise Errno::ECONNREFUSED, 'connect(2)' }
      run_main(['FF0080'], connect: refusing, stderr:)

      assert_includes stderr.string, 'case-rgb: OpenRGB server at 127.0.0.1:6742: Connection refused - connect(2)'
    end
  end
end
