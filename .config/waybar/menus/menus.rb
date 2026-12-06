#!/usr/bin/env ruby
# frozen_string_literal: true

# hotglass bar menus: calendar (clock), power, wifi (network), media
# (mpris), claude (usage) and sound (volume), in one resident process. Each
# menu is a layer-shell dropdown under the bar with a click catcher beneath
# it: click anywhere else or press Esc to close; opening a menu closes any
# other. The bar has no tooltips; these menus are where detail lives.
#
#   menus.rb --gapplication-service   start resident (Hyprland does this at login)
#   toggle.sh <menu>                  toggle a menu over D-Bus (~15ms), or
#                                     start this script with the name (~1s)
#
# Loading the GTK gems takes about a second, which is why it stays resident.
# gtk4-layer-shell must be loaded before libwayland, so the script re-execs
# itself with it preloaded. Needs the ruby-gnome gtk4 gem (`gem install
# gtk4`). Styling: menus.css, generated from hotglass/templates/menus.css.erb.
# After editing these files, restart it: pkill -f menus.rb, then toggle.sh.

require "rbconfig"

LAYER_SHELL_LIB = "/usr/lib/libgtk4-layer-shell.so"
if File.exist?(LAYER_SHELL_LIB) && !ENV.fetch("LD_PRELOAD", "").include?(LAYER_SHELL_LIB)
  preload = [LAYER_SHELL_LIB, ENV.fetch("LD_PRELOAD", nil)].compact.reject(&:empty?).join(":")
  exec({ "LD_PRELOAD" => preload }, RbConfig.ruby, __FILE__, *ARGV)
end

require "gtk4"
require_relative "ui"
require_relative "calendar_menu"
require_relative "power_menu"
require_relative "wifi_menu"
require_relative "media_menu"
require_relative "claude_menu"
require_relative "sound_menu"
require_relative "hyprland"

APP_ID = "dev.jake.hotglass.menus"
CSS_PATH = File.join(__dir__, "menus.css")

# Which menu is open, and its window and catcher. The one stateful piece;
# menus themselves are built fresh on every open. Each menu opens under the
# bar item that was clicked: centred on the pointer, which `pointer` reports
# as { x:, monitor_width: } (nil keeps the menu top-right).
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

    open(name)
  end

  def open(name)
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

    MenuUI.place_at(menu, MenuUI.left_margin(at[:x], at[:monitor_width], menu.default_width, @offset))
  end
end

def load_css
  return unless File.exist?(CSS_PATH)

  provider = Gtk::CssProvider.new
  provider.load(path: CSS_PATH)
  Gtk::StyleContext.add_provider_for_display(Gdk::Display.default, provider, Gtk::StyleProvider::PRIORITY_USER + 1)
end

MENU_NAMES = %w[calendar power wifi media claude sound].freeze

# Menus with live state open with their last snapshot already rendered (no
# pop-in), each from its own cache Hash: Wi-Fi is fetched at startup and
# kept warm with a cheap cached read every minute (each open refreshes it
# too); media and sound follow playerctl and pactl for the life of the
# process. The Claude menu reads the bar module's cache file.
def builders(caches)
  {
    "calendar" => CalendarMenu.method(:build),
    "power" => PowerMenu.method(:build),
    "wifi" => ->(app, **options) { WifiMenu.build(app, cache: caches.fetch(:wifi), **options) },
    "media" => ->(app, **options) { MediaMenu.build(app, cache: caches.fetch(:media), **options) },
    "claude" => ClaudeMenu.method(:build),
    "sound" => ->(app, **options) { SoundMenu.build(app, cache: caches.fetch(:sound), **options) },
  }
end

app = Gtk::Application.new(APP_ID, :handles_command_line)
host = nil

app.signal_connect("startup") do |application|
  application.hold # stay resident between opens
  load_css
  caches = { wifi: {}, media: {}, sound: {} }
  keep_warm = -> { WifiMenu.fetch { |snapshot| caches[:wifi][:snapshot] = snapshot } }
  keep_warm.call
  GLib::Timeout.add_seconds(60) do
    keep_warm.call
    true # keep repeating
  end
  MediaMenu.watch(caches[:media])
  SoundMenu.watch(caches[:sound])
  host = MenuHost.new(application, builders(caches),
                      offset: MenuUI.overlay_offset, pointer: Hyprland.method(:pointer))
  MENU_NAMES.each do |name|
    action = Gio::SimpleAction.new(name)
    action.signal_connect("activate") { host.toggle(name) }
    application.add_action(action)
  end
end

# `menus.rb power` (or a second launch) toggles that menu in the primary
# instance; with no name it just stays resident.
app.signal_connect("command-line") do |_application, command_line|
  name = command_line.arguments.drop(1).first
  host.toggle(name) if MENU_NAMES.include?(name)
  0
end

exit(app.run([$PROGRAM_NAME, *ARGV]))
