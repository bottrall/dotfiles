#!/usr/bin/env ruby
# frozen_string_literal: true

# Case fan RGB for hypridle: every LED on the MSI board to one colour in its
# Static mode, through the resident OpenRGB SDK server
# (.config/systemd/user/openrgb.service).
#
#   case-rgb.rb 000000   # off
#   case-rgb.rb FF0080   # the pink
#
# Not `openrgb -m static -c`: something in each session leaves the server
# holding Static's colour mode as random (a mode Static doesn't even offer),
# and the CLI only writes -c colours for per-LED and mode-specific modes, so
# it does nothing, exits 0, and keeps doing nothing until the server restarts.
# This sets the colour mode to per-LED on every call, then reads the state
# back and exits non-zero if the server didn't take it.

require "socket"

module CaseRgb
  DEVICE = "MSI PRO B650M-P"
  MODE = "Static"
  HOST = "127.0.0.1"
  PORT = 6742
  TIMEOUT = 5

  # SDK protocol spoken. v3 is the newest whose controller data has no zone
  # segments (v4) or flags (v5) to walk past.
  PROTOCOL = 3
  PER_LED = 1

  # Packet ids, from OpenRGB's NetworkProtocol.h.
  REQUEST_CONTROLLER_COUNT = 0
  REQUEST_CONTROLLER_DATA = 1
  REQUEST_PROTOCOL_VERSION = 40
  SET_CLIENT_NAME = 50
  UPDATE_LEDS = 1050
  UPDATE_MODE = 1101

  # A mode's name is followed by these u32s: value, flags, speed min/max,
  # brightness min/max, colours min/max, speed, brightness, direction,
  # colour mode. Then a u16 colour count and the colours.
  MODE_FIELDS = 12
  COLOR_MODE_FIELD = 11

  # Byte encoding for the SDK wire format (little-endian throughout).
  module Wire
    module_function

    def packet(id, device: 0, payload: "".b)
      ["ORGB", device, id, payload.bytesize].pack("a4VVV") + payload
    end

    def u32(value) = [value].pack("V")

    def string(text) = [text.bytesize + 1].pack("v") + text.b + "\0"

    # [string, offset after it]
    def read_string(buf, off)
      length = buf.unpack1("v", offset: off)
      [buf.byteslice(off + 2, length).delete_suffix("\0"), off + 2 + length]
    end

    # "FF0080" -> OpenRGB's RGBColor, red in the low byte.
    def color(hex) = hex.scan(/\h\h/).map { _1.to_i(16) }.each_with_index.sum { |byte, i| byte << (8 * i) }

    # RGBColor -> "FF0080".
    def hex(color) = (0..2).map { format("%02X", (color >> (8 * _1)) & 0xFF) }.join
  end

  # Decoding a protocol-v3 controller description.
  module Controller
    module_function

    def parse(buf)
      name, off = Wire.read_string(buf, 8) # after data size and device type
      off = 5.times.reduce(off) { |o, _| Wire.read_string(buf, o).last } # vendor … location
      mode_count, active_mode = buf.unpack("vl<", offset: off)
      modes, off = modes(buf, off + 6, mode_count)
      colors_at = leds_end(buf, zones_end(buf, off))
      colors = buf.unpack("V#{buf.unpack1('v', offset: colors_at)}", offset: colors_at + 2)
      { name:, active_mode:, modes:, colors: }
    end

    # Each mode keeps its raw bytes so an update can resend it with only the
    # colour mode changed. [modes, offset after them]
    def modes(buf, off, count)
      count.times.reduce([[], off]) do |(modes, start), _|
        name, fields = Wire.read_string(buf, start)
        colors = buf.unpack1("v", offset: fields + (4 * MODE_FIELDS))
        stop = fields + (4 * MODE_FIELDS) + 2 + (4 * colors)
        color_mode_at = fields + (4 * COLOR_MODE_FIELD)
        mode = {
          name:,
          raw: buf.byteslice(start...stop),
          color_mode: buf.unpack1("V", offset: color_mode_at),
          color_mode_at: color_mode_at - start
        }
        [modes + [mode], stop]
      end
    end

    # Zone: name, type, LEDs min/max/count, then a u16 matrix byte length and
    # the matrix.
    def zones_end(buf, off)
      buf.unpack1("v", offset: off).times.reduce(off + 2) do |start, _|
        fields = Wire.read_string(buf, start).last
        fields + 18 + buf.unpack1("v", offset: fields + 16)
      end
    end

    # LED: name, then a u32 value.
    def leds_end(buf, off)
      buf.unpack1("v", offset: off).times.reduce(off + 2) { |start, _| Wire.read_string(buf, start).last + 4 }
    end
  end

  # Request payloads, each led by its own size as the server expects.
  module Request
    module_function

    def update_mode(index, mode)
      raw = mode[:raw]
      at = mode[:color_mode_at]
      sized([index].pack("l<") + raw.byteslice(0, at) + Wire.u32(PER_LED) + raw.byteslice((at + 4)..))
    end

    def update_leds(color, count) = sized([count].pack("v") + Array.new(count, color).pack("V*"))

    def sized(body) = Wire.u32(body.bytesize + 4) + body
  end

  # What the server should now report, as a result rather than a raise.
  def self.verify(controller, mode_index, color)
    mode = controller[:modes][mode_index]
    if controller[:active_mode] != mode_index then [:error, "active mode is #{controller[:modes][controller[:active_mode]]&.dig(:name)}"]
    elsif mode[:color_mode] != PER_LED then [:error, "#{MODE} colour mode is #{mode[:color_mode]}, not per-LED"]
    elsif controller[:colors].uniq != [color] then [:error, "LEDs are #{controller[:colors].uniq.map { Wire.hex(_1) }}"]
    else [:ok, "#{controller[:name]}: #{MODE} #{Wire.hex(color)}"]
    end
  end

  # The I/O edge: everything that touches the socket.
  module Session
    module_function

    def receive(sock)
      header = sock.read(16)
      raise EOFError, "server closed the connection" unless header&.bytesize == 16

      sock.read(header.unpack1("V", offset: 12))
    end

    def request(sock, id, device: 0, payload: "".b)
      sock.write(Wire.packet(id, device:, payload:))
      receive(sock)
    end

    def fetch(sock, index)
      Controller.parse(request(sock, REQUEST_CONTROLLER_DATA, device: index, payload: Wire.u32(PROTOCOL)))
    end

    def apply(sock, color)
      sock.write(Wire.packet(SET_CLIENT_NAME, payload: Wire.string("case-rgb")))
      request(sock, REQUEST_PROTOCOL_VERSION, payload: Wire.u32(PROTOCOL))
      count = request(sock, REQUEST_CONTROLLER_COUNT).unpack1("V")
      index, controller = (0...count).lazy.map { [_1, fetch(sock, _1)] }.find { |_, c| c[:name].include?(DEVICE) }
      return [:error, "no #{DEVICE} among #{count} controllers"] unless controller

      mode_index = controller[:modes].index { _1[:name] == MODE }
      return [:error, "#{controller[:name]} has no #{MODE} mode"] unless mode_index

      sock.write(Wire.packet(UPDATE_MODE, device: index, payload: Request.update_mode(mode_index, controller[:modes][mode_index])))
      sock.write(Wire.packet(UPDATE_LEDS, device: index, payload: Request.update_leds(color, controller[:colors].size)))
      CaseRgb.verify(fetch(sock, index), mode_index, color)
    end
  end

  # After a restart the server listens at once but takes ~3s to detect the
  # board, so the retry polls rather than trying once.
  RETRIES = 20
  RETRY_PAUSE = 0.5

  # Calls attempt up to `tries` times, pausing between, until it returns :ok.
  def self.retrying(attempt, tries:, pause:, sleeper:)
    tries.times.reduce(nil) do |last, i|
      break last if last&.first == :ok

      sleeper.call(pause) if i.positive?
      attempt.call
    end
  end

  # connect: yields a socket to the block. restart: restarts the server.
  def self.main(argv, connect:, restart:, sleeper:, out: $stdout, err: $stderr)
    hex = argv.first.to_s.delete_prefix("#")
    unless hex.match?(/\A\h{6}\z/)
      err.puts "usage: case-rgb.rb RRGGBB"
      return 2
    end

    attempt = lambda do
      connect.call { |sock| Session.apply(sock, Wire.color(hex)) }
    rescue SystemCallError, IOError => e
      [:error, "OpenRGB server at #{HOST}:#{PORT}: #{e.message}"]
    end

    status, message = attempt.call
    unless status == :ok
      # The one thing known to clear the stuck colour mode.
      err.puts "case-rgb: #{message}; restarting the OpenRGB server"
      restart.call
      status, message = retrying(attempt, tries: RETRIES, pause: RETRY_PAUSE, sleeper:)
    end

    (status == :ok ? out : err).puts("case-rgb: #{message}")
    status == :ok ? 0 : 1
  end
end

if $PROGRAM_NAME == __FILE__
  connect = lambda do |&use|
    Socket.tcp(CaseRgb::HOST, CaseRgb::PORT, connect_timeout: CaseRgb::TIMEOUT) do |sock|
      sock.timeout = CaseRgb::TIMEOUT
      use.call(sock)
    end
  end
  restart = -> { system("systemctl", "--user", "restart", "openrgb.service") }
  exit CaseRgb.main(ARGV, connect:, restart:, sleeper: Kernel.method(:sleep))
end
