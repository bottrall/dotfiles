# frozen_string_literal: true

require 'erb'

class Dotfiles::Hotglass::Context
  # @rbs @tokens: Hash[String, untyped]
  # @rbs @colors: Hash[Symbol, Dotfiles::Hotglass::color]

  # @rbs tokens: Hash[String, untyped]
  # @rbs colors: Hash[Symbol, Dotfiles::Hotglass::color]
  # @rbs return: void
  def initialize(tokens:, colors:)
    @tokens = tokens
    @colors = colors
    freeze
  end

  # @rbs return: Hash[String, untyped]
  def t = @tokens

  # @rbs source: String
  # @rbs return: String
  def render(source) = ERB.new(source, trim_mode: '-').result(binding)

  # @rbs name: Symbol
  # @rbs return: String
  def c(name) = Dotfiles::Hotglass::Colors.css(@colors.fetch(name))

  # @rbs name: Symbol
  # @rbs return: String
  def a(name) = Dotfiles::Hotglass::Colors.hexa(@colors.fetch(name))

  # @rbs name: Symbol
  # @rbs return: String
  def flat(name) = "##{Dotfiles::Hotglass::Colors.flat(@colors.fetch(name))}"

  # @rbs color: Dotfiles::Hotglass::color
  # @rbs return: String
  def css_color(color) = Dotfiles::Hotglass::Colors.css(color)

  # @rbs return: String
  def header = Dotfiles::Hotglass::HEADER

  # @rbs value: Integer
  # @rbs return: Integer
  def sp(value)
    scale = @tokens.fetch('space')
    raise ArgumentError, "#{value}px is off the space scale #{scale}" unless scale.include?(value)

    value
  end

  # @rbs value: Integer
  # @rbs return: String
  def px(value) = "#{sp(value)}px"

  # @rbs name: Symbol
  # @rbs return: Integer
  def size(name) = step(name)[0]

  # @rbs name: Symbol
  # @rbs return: String
  def font(name)
    px_size, weight, tracking = step(name)
    declarations = ["font-size: #{px_size}px;", "font-weight: #{weight};"]
    return declarations.join(' ') if tracking.zero?

    (declarations + ["letter-spacing: #{format('%g', (px_size * tracking).round(2))}px;"]).join(' ')
  end

  # @rbs return: String
  def ui_family = %("#{type.fetch('ui')}", "#{type.fetch('glyphs')}", sans-serif)

  # @rbs return: String
  def ui_name = type.fetch('ui')

  # @rbs return: String
  def mono_name = type.fetch('mono')

  # @rbs return: Integer
  def mono_size = type.fetch('mono_size')

  # @rbs name: Symbol
  # @rbs return: String
  def ms(name) = "#{@tokens.fetch('motion').fetch(name.to_s)}ms"

  # @rbs name: Symbol
  # @rbs return: String
  def curve(name) = "cubic-bezier(#{@tokens.fetch('motion').fetch("#{name}_curve").join(', ')})"

  # @rbs return: String
  def mark = "#{shape.fetch('mark')}px"

  # @rbs return: String
  def bar_mark = "#{shape.fetch('bar_mark')}px"

  # @rbs return: String
  def edge = "#{shape.fetch('edge')}px"

  private

  # @rbs name: Symbol
  # @rbs return: Array[untyped]
  def step(name) = type.fetch('scale').fetch(name.to_s)

  # @rbs return: Hash[String, untyped]
  def type = @tokens.fetch('type')

  # @rbs return: Hash[String, untyped]
  def shape = @tokens.fetch('shape')
end
