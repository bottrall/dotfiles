# frozen_string_literal: true

class FakeOpenRgb
  attr_reader :written

  def self.description(name:, modes:, colors:, active_mode: 0)
    labels = %w[vendor description version serial location].map { string(it) }.join
    head = [[0, 0].pack('VV'), string(name), labels, [modes.size, active_mode].pack('vl<')].join
    zone = [1].pack('v') + string('JRAINBOW1') + [0, 0, 0, 0].pack('V*') + [2, 0].pack('vv')
    leds = [colors.size].pack('v') + colors.map.with_index { |_, i| string("LED #{i}") + [0].pack('V') }.join
    head + modes.map { |label, color_mode| mode(label, color_mode) }.join + zone + leds +
      [colors.size].pack('v') + colors.pack('V*')
  end

  def self.mode(label, color_mode) = string(label) + (Array.new(11, 0) + [color_mode]).pack('V*') + [1, 0xFF].pack('vV')

  def self.string(text) = Dotfiles::CaseRgb::Wire.string(text)

  def initialize(before:, after: before, silent: false)
    @before = before
    @after = after
    @silent = silent
    @updated = false
    @inbox = +''.b
    @written = []
  end

  def write(bytes)
    @written << bytes
    device, id = bytes.unpack('x4VV')
    @updated ||= id == Dotfiles::CaseRgb::UPDATE_LEDS
    reply = respond(id, device)
    @inbox << Dotfiles::CaseRgb::Wire.packet(id, device:, payload: reply) if reply && !@silent
    bytes.bytesize
  end

  def read(length)
    return nil if @inbox.empty?

    @inbox.slice!(0, length)
  end

  private

  def respond(id, device)
    case id
    when Dotfiles::CaseRgb::REQUEST_PROTOCOL_VERSION then Dotfiles::CaseRgb::Wire.u32(Dotfiles::CaseRgb::PROTOCOL)
    when Dotfiles::CaseRgb::REQUEST_CONTROLLER_COUNT then Dotfiles::CaseRgb::Wire.u32(@before.size)
    when Dotfiles::CaseRgb::REQUEST_CONTROLLER_DATA then (@updated ? @after : @before).fetch(device)
    end
  end
end
