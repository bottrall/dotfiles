# frozen_string_literal: true

module Dotfiles::CaseRgb::Wire
  extend self

  # @rbs id: Integer
  # @rbs device: Integer
  # @rbs payload: String
  # @rbs return: String
  def packet(id, device: 0, payload: ''.b)
    ['ORGB', device, id, payload.bytesize].pack('a4VVV') + payload
  end

  # @rbs value: Integer
  # @rbs return: String
  def u32(value) = [value].pack('V')

  # @rbs text: String
  # @rbs return: String
  def string(text) = [text.bytesize + 1, text].pack('vZ*')

  # @rbs buffer: String
  # @rbs offset: Integer
  # @rbs return: Integer
  def read_u16(buffer, offset) = buffer.unpack1('v', offset:).to_i

  # @rbs buffer: String
  # @rbs offset: Integer
  # @rbs return: Integer
  def read_u32(buffer, offset) = buffer.unpack1('V', offset:).to_i

  # @rbs buffer: String
  # @rbs offset: Integer
  # @rbs return: [String, Integer]
  def read_string(buffer, offset)
    length = read_u16(buffer, offset)
    [buffer.byteslice(offset + 2, length).to_s.delete_suffix("\0"), offset + 2 + length]
  end

  # @rbs hex: String
  # @rbs return: Integer
  def color(hex) = hex.each_char.each_slice(2).with_index.sum { |pair, i| pair.join.to_i(16) << (8 * i) }

  # @rbs color: Integer
  # @rbs return: String
  def hex(color) = (0..2).map { format('%02X', (color >> (8 * it)) & 0xFF) }.join
end
