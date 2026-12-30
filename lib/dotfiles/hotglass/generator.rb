# frozen_string_literal: true

require 'fileutils'
require 'json'
require 'yaml'

module Dotfiles::Hotglass::Generator
  TEMPLATES = {
    'waybar.css.erb' => '../waybar/style.css',
    'wofi.css.erb' => '../wofi/style.css',
    'swaync.css.erb' => '../swaync/style.css',
    'swayosd.css.erb' => '../swayosd/style.css',
    'gtk4.css.erb' => '../gtk-4.0/gtk.css',
    'gtk3.css.erb' => '../gtk-3.0/gtk.css',
    'hyprlock.conf.erb' => '../hypr/hyprlock.conf',
    'ghostty.conf.erb' => '../ghostty/hotglass.conf',
    'menus.css.erb' => '../waybar/menus/menus.css'
  }.freeze #: Hash[String, String]
  T3CODE_CSS = 'templates/t3code.css.erb' #: String
  T3CODE_THEME = '../../.t3/userdata/themes/hotglass.json' #: String
  ICON_DIR = '../../.local/share/icons/hotglass' #: String

  Splice = Data.define(
    :path, #: String
    :start, #: String
    :stop, #: String
    :block #: String
  )

  extend self

  # @rbs argv: Array[String]
  # @rbs dir: String
  # @rbs stdout: IO
  # @rbs stderr: IO
  # @rbs return: Integer
  def run(argv, dir:, stdout:, stderr:)
    tokens = YAML.load_file(File.join(dir, 'tokens.yml'))
    checks = Dotfiles::Hotglass::Audit.checks(tokens)
    failures = checks.reject(&:pass)
    return report(checks, failures, stdout) if argv.include?('--check')
    return refuse("contrast audit failed — nothing written\n#{Dotfiles::Hotglass::Audit.table(failures)}", stderr) \
      unless failures.empty?

    planned = plan(tokens, ->(path) { File.read(File.join(dir, path)) })
    missing = planned.select { |_, content| content.nil? }.keys
    return refuse("marker block not found in #{missing.join(', ')} — nothing written", stderr) unless missing.empty?

    planned.each { |path, content| write(File.join(dir, path), content.to_s) }
    stdout.puts "hotglass: contrast ok (#{checks.size} checks); wrote #{TEMPLATES.size} templates, colors.css, " \
                'hotglass.lua, clipse, T3 Code, starship, satty, DESIGN.md table, icon theme'
    0
  end

  # @rbs tokens: Hash[String, untyped]
  # @rbs read: ^(String) -> String
  # @rbs return: Hash[String, String?]
  def plan(tokens, read)
    colors = Dotfiles::Hotglass::Colors.table(tokens)
    context = Dotfiles::Hotglass::Context.new(tokens:, colors:)
    t3code = Dotfiles::Hotglass::Outputs.t3code_theme(colors, context.render(read.call(T3CODE_CSS)))
    TEMPLATES.to_h { |template, path| [path, context.render(read.call(File.join('templates', template)))] }
             .merge(
               'colors.css' => Dotfiles::Hotglass::Outputs.colors_css(colors),
               'hotglass.lua' => Dotfiles::Hotglass::Outputs.hyprland_lua(tokens, colors),
               '../clipse/custom_theme.json' => "#{JSON.pretty_generate(Dotfiles::Hotglass::Outputs.clipse_theme(colors))}\n",
               T3CODE_THEME => "#{JSON.pretty_generate(t3code)}\n"
             )
             .merge(Dotfiles::Hotglass::Icons.theme(colors).transform_keys { File.join(ICON_DIR, it) })
             .merge(splices(colors).to_h { |item| [item.path, splice(read.call(item.path), item)] })
  end

  # @rbs source: String
  # @rbs item: Splice
  # @rbs return: String?
  def splice(source, item)
    pattern = /#{Regexp.escape(item.start)}.*?#{Regexp.escape(item.stop)}/m
    return nil unless source.match?(pattern)

    source.sub(pattern) { "#{item.start}\n#{item.block}\n#{item.stop}" }
  end

  private

  # @rbs colors: Hash[Symbol, Dotfiles::Hotglass::color]
  # @rbs return: Array[Splice]
  def splices(colors)
    [
      Splice.new(
        path: '../starship.toml',
        start: '# hotglass:begin',
        stop: '# hotglass:end',
        block: Dotfiles::Hotglass::Outputs.starship_block(colors)
      ),
      Splice.new(
        path: '../satty/config.toml',
        start: '# hotglass:begin',
        stop: '# hotglass:end',
        block: Dotfiles::Hotglass::Outputs.satty_block(colors)
      ),
      Splice.new(
        path: 'DESIGN.md',
        start: '<!-- hotglass:tokens:begin -->',
        stop: '<!-- hotglass:tokens:end -->',
        block: Dotfiles::Hotglass::Outputs.design_table(colors)
      )
    ]
  end

  # @rbs checks: Array[Dotfiles::Hotglass::Audit::Check]
  # @rbs failures: Array[Dotfiles::Hotglass::Audit::Check]
  # @rbs stdout: IO
  # @rbs return: Integer
  def report(checks, failures, stdout)
    stdout.puts 'hotglass: contrast audit (text tiers and accent over each surface and backdrop)',
                Dotfiles::Hotglass::Audit.table(checks)
    failures.empty? ? 0 : 1
  end

  # @rbs message: String
  # @rbs stderr: IO
  # @rbs return: Integer
  def refuse(message, stderr)
    stderr.puts "hotglass: #{message}"
    1
  end

  # @rbs path: String
  # @rbs content: String
  # @rbs return: void
  def write(path, content)
    FileUtils.mkdir_p(File.dirname(path))
    File.write(path, content)
  end
end
