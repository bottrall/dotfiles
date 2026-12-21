# frozen_string_literal: true

module Dotfiles::CaseRgb
  DEVICE = 'MSI PRO B650M-P' #: String
  MODE = 'Static' #: String
  HOST = '127.0.0.1' #: String
  PORT = 6742 #: Integer
  TIMEOUT = 5 #: Integer
  PROTOCOL = 3 #: Integer
  PER_LED = 1 #: Integer
  REQUEST_CONTROLLER_COUNT = 0 #: Integer
  REQUEST_CONTROLLER_DATA = 1 #: Integer
  REQUEST_PROTOCOL_VERSION = 40 #: Integer
  SET_CLIENT_NAME = 50 #: Integer
  UPDATE_LEDS = 1050 #: Integer
  UPDATE_MODE = 1101 #: Integer
  MODE_FIELDS = 12 #: Integer
  COLOR_MODE_FIELD = 11 #: Integer
  RETRIES = 20 #: Integer
  RETRY_PAUSE = 0.5 #: Float

  Mode = Data.define(
    :name, #: String
    :raw, #: String
    :color_mode, #: Integer
    :color_mode_at #: Integer
  )

  Controller = Data.define(
    :name, #: String
    :active_mode, #: Integer
    :modes, #: Array[Mode]
    :colors #: Array[Integer]
  )

  # @rbs!
  #   type result = [:ok | :error, String]

  extend self

  # @rbs controller: Controller
  # @rbs mode_index: Integer
  # @rbs color: Integer
  # @rbs return: result
  def verify(controller, mode_index, color)
    mode = controller.modes.fetch(mode_index)
    if controller.active_mode != mode_index
      [:error, "active mode is #{controller.modes[controller.active_mode]&.name}"]
    elsif mode.color_mode != PER_LED
      [:error, "#{MODE} colour mode is #{mode.color_mode}, not per-LED"]
    elsif controller.colors.uniq != [color]
      [:error, "LEDs are #{controller.colors.uniq.map { Dotfiles::CaseRgb::Wire.hex(it) }}"]
    else
      [:ok, "#{controller.name}: #{MODE} #{Dotfiles::CaseRgb::Wire.hex(color)}"]
    end
  end

  # @rbs attempt: ^() -> result
  # @rbs tries: Integer
  # @rbs pause: Float
  # @rbs sleeper: ^(Float) -> void
  # @rbs return: result
  def retrying(attempt, tries:, pause:, sleeper:)
    first = attempt.call
    (tries - 1).times.reduce(first) do |last, _|
      break last if last.first == :ok

      sleeper.call(pause)
      attempt.call
    end
  end

  # @rbs argv: Array[String]
  # @rbs connect: ^() { (::Socket) -> result } -> result
  # @rbs restart: ^() -> void
  # @rbs sleeper: ^(Float) -> void
  # @rbs stdout: IO
  # @rbs stderr: IO
  # @rbs return: Integer
  def main(argv, connect:, restart:, sleeper:, stdout:, stderr:)
    hex = argv.first.to_s.delete_prefix('#')
    unless hex.match?(/\A\h{6}\z/)
      stderr.puts 'usage: case_rgb.rb RRGGBB'
      return 2
    end

    attempt = -> { apply(connect, Dotfiles::CaseRgb::Wire.color(hex)) }
    status, message = attempt.call
    unless status == :ok
      stderr.puts "case-rgb: #{message}; restarting the OpenRGB server"
      restart.call
      status, message = retrying(attempt, tries: RETRIES, pause: RETRY_PAUSE, sleeper:)
    end

    (status == :ok ? stdout : stderr).puts("case-rgb: #{message}")
    status == :ok ? 0 : 1
  end

  private

  # @rbs connect: ^() { (::Socket) -> result } -> result
  # @rbs color: Integer
  # @rbs return: result
  def apply(connect, color)
    connect.call { |sock| Dotfiles::CaseRgb::Session.apply(sock, color) }
  rescue SystemCallError, IOError => e
    [:error, "OpenRGB server at #{HOST}:#{PORT}: #{e.message}"]
  end
end
