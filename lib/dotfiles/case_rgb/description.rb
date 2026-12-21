# frozen_string_literal: true

module Dotfiles::CaseRgb::Description
  extend self

  # @rbs buffer: String
  # @rbs return: Dotfiles::CaseRgb::Controller
  def parse(buffer)
    name, offset = Dotfiles::CaseRgb::Wire.read_string(buffer, 8)
    offset = 5.times.reduce(offset) { |at, _| Dotfiles::CaseRgb::Wire.read_string(buffer, at).last }
    mode_count = Dotfiles::CaseRgb::Wire.read_u16(buffer, offset)
    active_mode = buffer.unpack1('l<', offset: offset + 2).to_i
    modes, offset = modes(buffer, offset + 6, mode_count)
    colors_at = leds_end(buffer, zones_end(buffer, offset))
    count = Dotfiles::CaseRgb::Wire.read_u16(buffer, colors_at)
    colors = buffer.unpack("V#{count}", offset: colors_at + 2).map(&:to_i)
    Dotfiles::CaseRgb::Controller.new(name:, active_mode:, modes:, colors:)
  end

  private

  # @rbs buffer: String
  # @rbs offset: Integer
  # @rbs count: Integer
  # @rbs return: [Array[Dotfiles::CaseRgb::Mode], Integer]
  def modes(buffer, offset, count)
    initial = [[], offset] #: [Array[Dotfiles::CaseRgb::Mode], Integer]
    count.times.reduce(initial) do |(modes, start), _|
      mode, stop = mode(buffer, start)
      [modes + [mode], stop]
    end
  end

  # @rbs buffer: String
  # @rbs start: Integer
  # @rbs return: [Dotfiles::CaseRgb::Mode, Integer]
  def mode(buffer, start)
    name, fields = Dotfiles::CaseRgb::Wire.read_string(buffer, start)
    colors = Dotfiles::CaseRgb::Wire.read_u16(buffer, fields + (4 * Dotfiles::CaseRgb::MODE_FIELDS))
    stop = fields + (4 * Dotfiles::CaseRgb::MODE_FIELDS) + 2 + (4 * colors)
    color_mode_at = fields + (4 * Dotfiles::CaseRgb::COLOR_MODE_FIELD)
    mode = Dotfiles::CaseRgb::Mode.new(
      name:,
      raw: buffer.byteslice(start...stop).to_s,
      color_mode: Dotfiles::CaseRgb::Wire.read_u32(buffer, color_mode_at),
      color_mode_at: color_mode_at - start
    )
    [mode, stop]
  end

  # @rbs buffer: String
  # @rbs offset: Integer
  # @rbs return: Integer
  def zones_end(buffer, offset)
    Dotfiles::CaseRgb::Wire.read_u16(buffer, offset).times.reduce(offset + 2) do |start, _|
      fields = Dotfiles::CaseRgb::Wire.read_string(buffer, start).last
      fields + 18 + Dotfiles::CaseRgb::Wire.read_u16(buffer, fields + 16)
    end
  end

  # @rbs buffer: String
  # @rbs offset: Integer
  # @rbs return: Integer
  def leds_end(buffer, offset)
    Dotfiles::CaseRgb::Wire.read_u16(buffer, offset).times.reduce(offset + 2) do |start, _|
      Dotfiles::CaseRgb::Wire.read_string(buffer, start).last + 4
    end
  end
end
