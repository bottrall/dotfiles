# frozen_string_literal: true

module Dotfiles::Hotglass::ColorMath
  LUMINANCE_WEIGHTS = [0.2126, 0.7152, 0.0722].freeze #: Array[Float]

  extend self

  # @rbs hex6: String
  # @rbs return: Array[Integer]
  def rgb(hex6) = hex6.each_char.each_slice(2).map { |pair| pair.join.to_i(16) }

  # @rbs channels: Array[Float]
  # @rbs return: String
  def hex(channels) = channels.map { format('%02X', it.round.clamp(0, 255)) }.join

  # @rbs color: String
  # @rbs alpha: Float
  # @rbs backdrop: String
  # @rbs return: String
  def over(color, alpha, backdrop)
    ground = rgb(backdrop)
    hex(rgb(color).map.with_index { |channel, i| (channel * alpha) + (ground.fetch(i) * (1 - alpha)) })
  end

  # @rbs hex6: String
  # @rbs return: Float
  def luminance(hex6)
    linear = rgb(hex6).map { it / 255.0 }.map { it <= 0.04045 ? it / 12.92 : ((it + 0.055) / 1.055)**2.4 }
    LUMINANCE_WEIGHTS.map.with_index { |weight, i| linear.fetch(i) * weight }.sum
  end

  # @rbs first: String
  # @rbs second: String
  # @rbs return: Float
  def contrast(first, second)
    lighter, darker = [luminance(first), luminance(second)].minmax.reverse
    (lighter.to_f + 0.05) / (darker.to_f + 0.05)
  end
end
