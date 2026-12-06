# frozen_string_literal: true

# Where the pointer is, from Hyprland. Menus open under the bar item that
# was clicked, and waybar doesn't say where its modules are, so the pointer
# at the moment of the click stands in for the item. This is the menus'
# only call into Hyprland.

require "json"

module Hyprland
  module_function

  # The monitor containing layout point (x, y), as { x:, y:, width: } in
  # logical pixels (Hyprland reports width in physical pixels).
  def monitor_at(monitors, x, y)
    monitors.map do |m|
      { x: m.fetch("x"), y: m.fetch("y"), width: (m.fetch("width") / m.fetch("scale").to_f).round,
        height: (m.fetch("height") / m.fetch("scale").to_f).round }
    end.find { |m| x.between?(m[:x], m[:x] + m[:width] - 1) && y.between?(m[:y], m[:y] + m[:height] - 1) }
  end

  def query(*args) = JSON.parse(IO.popen(["hyprctl", "-j", *args], err: File::NULL, &:read))

  # The pointer's x on its own monitor, and that monitor's width:
  # { x:, monitor_width: }. nil when Hyprland can't be asked.
  def pointer
    cursor = query("cursorpos")
    monitor = monitor_at(query("monitors"), cursor.fetch("x"), cursor.fetch("y"))
    monitor && { x: cursor.fetch("x") - monitor[:x], monitor_width: monitor[:width] }
  rescue Errno::ENOENT, JSON::ParserError, KeyError, TypeError, NoMethodError
    nil
  end
end
