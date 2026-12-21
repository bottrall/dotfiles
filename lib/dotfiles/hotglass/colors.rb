# frozen_string_literal: true

module Dotfiles::Hotglass::Colors
  extend self

  # @rbs tokens: Hash[String, untyped]
  # @rbs return: Hash[Symbol, Dotfiles::Hotglass::color]
  def table(tokens)
    accent = tokens.fetch('accent')
    {
      accent: [accent.fetch('base'), 1.0],
      accent_deep: [accent.fetch('deep'), 1.0],
      accent_soft: [accent.fetch('base'), accent.fetch('soft')],
      **tokens.fetch('status').to_h { |name, hex6| [name.to_sym, [hex6, 1.0]] },
      white: [Dotfiles::Hotglass::WHITE, 1.0],
      ink: [Dotfiles::Hotglass::BLACK, 1.0],
      **alpha_group(tokens, 'text', Dotfiles::Hotglass::WHITE),
      **alpha_group(tokens, 'fill', Dotfiles::Hotglass::WHITE),
      **alpha_group(tokens, 'edge', Dotfiles::Hotglass::WHITE),
      **alpha_group(tokens, 'surface', Dotfiles::Hotglass::BLACK),
      **tokens.fetch('raise').to_h do |name, alpha|
        [name.to_sym,
         [Dotfiles::Hotglass::ColorMath.over(Dotfiles::Hotglass::WHITE, alpha, Dotfiles::Hotglass::BLACK), 1.0]]
      end
    }.freeze #: Hash[Symbol, Dotfiles::Hotglass::color]
  end

  # @rbs color: Dotfiles::Hotglass::color
  # @rbs return: String
  def css(color)
    hex6, alpha = color
    return "##{hex6}" if alpha >= 1

    red, green, blue = Dotfiles::Hotglass::ColorMath.rgb(hex6)
    "rgba(#{red}, #{green}, #{blue}, #{format('%g', alpha)})"
  end

  # @rbs color: Dotfiles::Hotglass::color
  # @rbs return: String
  def hexa(color) = "#{color[0]}#{format('%02X', (color[1] * 255).round)}"

  # @rbs color: Dotfiles::Hotglass::color
  # @rbs return: String
  def flat(color) = Dotfiles::Hotglass::ColorMath.over(color[0], color[1], Dotfiles::Hotglass::BLACK)

  private

  # @rbs tokens: Hash[String, untyped]
  # @rbs group: String
  # @rbs base: String
  # @rbs return: Hash[Symbol, Dotfiles::Hotglass::color]
  def alpha_group(tokens, group, base) = tokens.fetch(group).to_h { |name, alpha| [:"#{group}_#{name}", [base, alpha]] }
end
