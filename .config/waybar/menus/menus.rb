#!/usr/bin/env ruby
# frozen_string_literal: true

require 'rbconfig'

LAYER_SHELL_LIB = '/usr/lib/libgtk4-layer-shell.so'
# gtk4-layer-shell works only when it's loaded before libwayland, which loading GTK pulls in first:
# https://github.com/wmww/gtk4-layer-shell/blob/main/linking.md
if File.exist?(LAYER_SHELL_LIB) && !ENV.fetch('LD_PRELOAD', '').include?(LAYER_SHELL_LIB)
  preload = [LAYER_SHELL_LIB, ENV.fetch('LD_PRELOAD', nil)].compact.reject(&:empty?).join(':')
  exec({ 'LD_PRELOAD' => preload }, RbConfig.ruby, __FILE__, *ARGV)
end

require File.expand_path('../../../boot', File.realpath(__dir__))
require 'gtk4'
require_relative 'ui'
require_relative 'calendar_menu'
require_relative 'power_menu'
require_relative 'wifi_menu'
require_relative 'media_menu'
require_relative 'claude_menu'
require_relative 'sound_menu'
require_relative 'hyprland'

APP_ID = 'dev.jake.hotglass.menus'
CSS_PATH = File.join(__dir__, 'menus.css')
MENU_NAMES = %w[calendar power wifi media claude sound].freeze

class MenuHost
  def initialize(app, builders, offset:, pointer:)
    @app = app
    @builders = builders
    @offset = offset
    @pointer = pointer
    @open = nil
    @windows = []
  end

  def toggle(name)
    return close if @open == name

    show(name)
  end

  def show(name)
    close
    builder = @builders.fetch(name)
    catcher = MenuUI.catcher(@app) { close }
    menu = builder.call(@app, offset: @offset, close: method(:close))
    place_under_pointer(menu)
    MenuUI.on_escape(menu) { close }
    @windows = [catcher, menu]
    @open = name
    @windows.each(&:present)
  end

  def close
    @windows.each(&:destroy)
    @windows = []
    @open = nil
  end

  private

  def place_under_pointer(menu)
    at = @pointer.call
    return unless at

    MenuUI.place_at(
      menu, Dotfiles::Menus::Placement.left_margin(at.left, at.monitor_width, menu.default_width, @offset)
    )
  end
end

def load_css
  return unless File.exist?(CSS_PATH)

  provider = Gtk::CssProvider.new
  provider.load(path: CSS_PATH)
  Gtk::StyleContext.add_provider_for_display(Gdk::Display.default, provider, Gtk::StyleProvider::PRIORITY_USER + 1)
end

def builders(caches)
  {
    'calendar' => CalendarMenu.method(:build),
    'power' => PowerMenu.method(:build),
    'wifi' => ->(app, **options) { WifiMenu.build(app, cache: caches.fetch(:wifi), **options) },
    'media' => ->(app, **options) { MediaMenu.build(app, cache: caches.fetch(:media), **options) },
    'claude' => ClaudeMenu.method(:build),
    'sound' => ->(app, **options) { SoundMenu.build(app, cache: caches.fetch(:sound), **options) }
  }
end

app = Gtk::Application.new(APP_ID, :handles_command_line)
host = nil

app.signal_connect('startup') do |application|
  application.hold
  load_css
  caches = { wifi: {}, media: {}, sound: {} }
  keep_warm = -> { WifiMenu.fetch { |snapshot| caches[:wifi][:snapshot] = snapshot } }
  keep_warm.call
  GLib::Timeout.add_seconds(60) do
    keep_warm.call
    true
  end
  MediaMenu.watch(caches[:media])
  SoundMenu.watch(caches[:sound])
  host = MenuHost.new(application, builders(caches), offset: MenuUI.overlay_offset, pointer: Hyprland.method(:pointer))
  MENU_NAMES.each do |name|
    action = Gio::SimpleAction.new(name)
    action.signal_connect('activate') { host.toggle(name) }
    application.add_action(action)
  end
end

app.signal_connect('command-line') do |_application, command_line|
  name = command_line.arguments.drop(1).first
  host.toggle(name) if MENU_NAMES.include?(name)
  0
end

exit(app.run([$PROGRAM_NAME, *ARGV]))
