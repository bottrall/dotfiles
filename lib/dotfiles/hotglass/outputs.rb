# frozen_string_literal: true

module Dotfiles::Hotglass::Outputs
  SATTY_SWATCHES = %i[accent red yellow green blue white ink].freeze #: Array[Symbol]
  T3CODE_ROLES = {
    canvas: :surface_window, chrome: :surface_window,
    toolbar: :surface_window, toolbarForeground: :text_primary, toolbarBorder: :edge_hairline,
    toolbarControl: :fill_subtle, toolbarControlForeground: :text_primary, toolbarControlHover: :fill_hover,
    surface: :fill_subtle, surfaceRaised: 'raise_3', surfaceOverlay: 'raise_2',
    text: :text_primary, textMuted: :text_secondary,
    border: :edge_default, input: :fill_control, focus: :accent,
    accent: :accent_deep, accentForeground: :white,
    secondary: :fill_hover, secondaryForeground: :text_primary,
    muted: :fill_hover, mutedForeground: :text_secondary,
    placeholder: :text_tertiary, secondaryLabel: :text_tertiary, iconMuted: :text_tertiary,
    error: :red, errorForeground: :red,
    warning: :yellow, warningForeground: :yellow,
    update: :blue, updateForeground: :blue,
    accentSurface: :fill_active, accentSurfaceForeground: :text_primary,
    messageSurface: 'raise_2', messageForeground: :text_primary,
    messageAction: :accent_deep, messageActionForeground: :white,
    codeBackground: 'raise_3', codeForeground: :text_primary,
    searchMatchBackground: :accent_soft, searchMatchForeground: :text_primary,
    searchMatchActiveBackground: :accent_deep, searchMatchActiveForeground: :white,
    sidebar: :fill_subtle, sidebarForeground: :text_primary, sidebarMutedForeground: :text_secondary,
    sidebarControlSurface: :fill_hover, sidebarRowHover: :fill_hover,
    sidebarRowActive: :fill_active, sidebarRowSelected: :fill_active, sidebarBorder: :edge_hairline,
    terminalBackground: :surface_window, terminalForeground: :text_primary,
    terminalCursor: :accent, terminalSelection: :accent_deep,
    terminalScrollbar: :fill_control, terminalScrollbarHover: :edge_strong
  }.freeze #: Hash[Symbol, Symbol | String]
  T3CODE_STATUS_SURFACES = { errorSurface: :red, warningSurface: :yellow, updateSurface: :blue }.freeze #: Hash[Symbol, Symbol]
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
  # @rbs css: String
  # @rbs return: Hash[Symbol, untyped]
  def t3code_theme(colors, css)
    ink = ->(name) { "##{Dotfiles::Hotglass::Colors.flat(colors.fetch(name.to_sym))}" }
    {
      name: 'hotglass',
      appearance: 'dark',
      canvas: ink.call(:surface_window),
      accent: ink.call(:accent_deep),
      colors: {
        **T3CODE_ROLES.transform_values(&ink),
        **T3CODE_STATUS_SURFACES.transform_values { tint(colors, it) },
        messageActionHover: hovered(colors, :accent_deep)
      },
      css:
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

  # @rbs colors: Hash[Symbol, Dotfiles::Hotglass::color]
  # @rbs name: Symbol
  # @rbs return: String
  def tint(colors, name)
    "##{Dotfiles::Hotglass::Colors.flat([colors.fetch(name)[0], colors.fetch(:accent_soft)[1]])}"
  end

  # @rbs colors: Hash[Symbol, Dotfiles::Hotglass::color]
  # @rbs name: Symbol
  # @rbs return: String
  def hovered(colors, name)
    light, alpha = colors.fetch(:fill_hover)
    "##{Dotfiles::Hotglass::ColorMath.over(light, alpha, colors.fetch(name)[0])}"
  end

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
      fade: window.fetch('fade'),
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
