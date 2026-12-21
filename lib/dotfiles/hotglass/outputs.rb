# frozen_string_literal: true

module Dotfiles::Hotglass::Outputs
  SATTY_SWATCHES = %i[accent red yellow green blue white ink].freeze #: Array[Symbol]
  HYPRLAND_SPEEDS = %w[fast base exit slow].freeze #: Array[String]

  extend self

  # @rbs colors: Hash[Symbol, Dotfiles::Hotglass::color]
  # @rbs return: String
  def colors_css(colors)
    defines = colors.map { |name, color| "@define-color #{css_name(name)} #{Dotfiles::Hotglass::Colors.css(color)};" }
    fallbacks = colors.filter_map do |name, (hex6, alpha)|
      next unless hex6 == Dotfiles::Hotglass::WHITE && alpha < 1

      "@define-color #{css_name(name)}-ink ##{Dotfiles::Hotglass::Colors.flat(colors.fetch(name))};"
    end
    (["/* #{Dotfiles::Hotglass::HEADER} */", ''] + defines +
      ['', '/* Opaque fallbacks: white-alpha tokens flattened over black. */'] + fallbacks + ['']).join("\n")
  end

  # @rbs tokens: Hash[String, untyped]
  # @rbs colors: Hash[Symbol, Dotfiles::Hotglass::color]
  # @rbs return: String
  def hyprland_lua(tokens, colors)
    body = hyprland_table(tokens, colors).map { |key, value| "  #{key} = #{lua_value(value)}," }.join("\n")
    "-- #{Dotfiles::Hotglass::HEADER}\nreturn {\n#{body}\n}\n"
  end

  # @rbs value: untyped
  # @rbs return: String
  def lua_value(value)
    case value
    when Hash then "{ #{value.map { |key, item| "#{key} = #{lua_value(item)}" }.join(', ')} }"
    when Array then "{ #{value.map { lua_value(it) }.join(', ')} }"
    when String then value.inspect
    else format('%g', value)
    end
  end

  # @rbs colors: Hash[Symbol, Dotfiles::Hotglass::color]
  # @rbs return: Hash[String, untyped]
  def clipse_theme(colors)
    ink = ->(name) { "##{Dotfiles::Hotglass::Colors.flat(colors.fetch(name.to_sym))}" }
    accent = ink.call(:accent)
    {
      '_comment' => Dotfiles::Hotglass::HEADER,
      'useCustomTheme' => true,
      'TitleFore' => ink.call(:text_primary), 'TitleBack' => ink.call('raise_1'),
      'TitleInfo' => ink.call(:text_secondary),
      'NormalTitle' => ink.call(:text_primary), 'DimmedTitle' => ink.call(:text_tertiary), 'SelectedTitle' => accent,
      'NormalDesc' => ink.call(:text_secondary), 'DimmedDesc' => ink.call(:text_tertiary), 'SelectedDesc' => accent,
      'StatusMsg' => ink.call(:green), 'PinIndicatorColor' => ink.call(:yellow),
      'SelectedBorder' => accent, 'SelectedDescBorder' => accent,
      'FilteredMatch' => accent, 'FilterPrompt' => accent, 'FilterInfo' => ink.call(:text_secondary),
      'FilterText' => ink.call(:text_primary), 'FilterCursor' => accent,
      'HelpKey' => ink.call(:text_tertiary), 'HelpDesc' => ink.call(:text_tertiary),
      'PageActiveDot' => accent, 'PageInactiveDot' => ink.call(:text_tertiary),
      'DividerDot' => ink.call(:text_tertiary),
      'PreviewedText' => ink.call(:text_primary), 'PreviewBorder' => ink.call(:edge_default)
    }
  end

  # @rbs colors: Hash[Symbol, Dotfiles::Hotglass::color]
  # @rbs return: String
  def starship_block(colors)
    ink = ->(name) { "\"##{Dotfiles::Hotglass::Colors.flat(colors.fetch(name.to_sym))}\"" }
    (["# #{Dotfiles::Hotglass::HEADER}", '[palettes.hotglass]',
      "accent = #{ink.call(:accent)}", "accentdeep = #{ink.call(:accent_deep)}"] +
      %i[red yellow green blue].map { "#{it} = #{ink.call(it)}" } +
      ["text = #{ink.call(:text_primary)}", "dim = #{ink.call(:text_secondary)}", "muted = #{ink.call(:text_tertiary)}",
       "ink = #{ink.call(:ink)}", "raise1 = #{ink.call('raise_1')}", "raise2 = #{ink.call('raise_2')}",
       "raise3 = #{ink.call('raise_3')}"]).join("\n")
  end

  # @rbs colors: Hash[Symbol, Dotfiles::Hotglass::color]
  # @rbs return: String
  def satty_block(colors)
    swatches = SATTY_SWATCHES.map { "\"##{Dotfiles::Hotglass::Colors.hexa(colors.fetch(it))}\"" }
    ["# #{Dotfiles::Hotglass::HEADER}", '[color-palette]', "palette = [#{swatches.join(', ')}]"].join("\n")
  end

  # @rbs colors: Hash[Symbol, Dotfiles::Hotglass::color]
  # @rbs return: String
  def design_table(colors)
    rows = colors.map { |name, color| "| `#{name.to_s.sub('_', '.')}` | `#{Dotfiles::Hotglass::Colors.css(color)}` |" }
    (["<!-- #{Dotfiles::Hotglass::HEADER} -->", '| Token | Value |', '|---|---|'] + rows).join("\n")
  end

  private

  # @rbs name: Symbol
  # @rbs return: String
  def css_name(name) = name.to_s.tr('_', '-')

  # @rbs tokens: Hash[String, untyped]
  # @rbs colors: Hash[Symbol, Dotfiles::Hotglass::color]
  # @rbs return: Hash[Symbol, untyped]
  def hyprland_table(tokens, colors)
    motion = tokens.fetch('motion')
    window = tokens.fetch('elevation').fetch('window')
    offset_x, offset_y, range, alpha = window.fetch('shadow')
    grid = tokens.fetch('grid')
    {
      color: colors.to_h { |name, color| [camel(name), "rgba(#{Dotfiles::Hotglass::Colors.hexa(color)})"] },
      border: tokens.fetch('shape').fetch('edge'),
      gapsIn: grid / 2,
      gapsOut: grid,
      dimInactive: window.fetch('dim_inactive'),
      shadow: {
        offset: [offset_x, offset_y],
        range:,
        color: "rgba(#{Dotfiles::Hotglass::Colors.hexa([Dotfiles::Hotglass::BLACK, alpha])})"
      },
      blur: tokens.fetch('blur').transform_keys(&:to_sym),
      speed: HYPRLAND_SPEEDS.to_h { [it.to_sym, motion.fetch(it) / 100.0] },
      curve: {
        enter: motion.fetch('enter_curve').each_slice(2).to_a,
        exit: motion.fetch('exit_curve').each_slice(2).to_a
      }
    }
  end

  # @rbs name: Symbol
  # @rbs return: String
  def camel(name) = name.to_s.gsub(/_(\w)/) { Regexp.last_match(1).to_s.upcase }
end
