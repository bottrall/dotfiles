# frozen_string_literal: true

module Dotfiles::CaseRgb::Request
  extend self

  # @rbs index: Integer
  # @rbs mode: Dotfiles::CaseRgb::Mode
  # @rbs return: String
  def update_mode(index, mode)
    raw = mode.raw
    at = mode.color_mode_at
    sized(
      [index].pack('l<') + raw.byteslice(0, at).to_s + Dotfiles::CaseRgb::Wire.u32(Dotfiles::CaseRgb::PER_LED) +
        raw.byteslice((at + 4)..).to_s
    )
  end

  # @rbs color: Integer
  # @rbs count: Integer
  # @rbs return: String
  def update_leds(color, count) = sized([count].pack('v') + Array.new(count, color).pack('V*'))

  private

  # @rbs body: String
  # @rbs return: String
  def sized(body) = Dotfiles::CaseRgb::Wire.u32(body.bytesize + 4) + body
end
