# frozen_string_literal: true

require 'json'

module Hyprland
  extend self

  def query(*args) = JSON.parse(IO.popen(['hyprctl', '-j', *args], err: File::NULL, &:read))

  def pointer
    Dotfiles::Menus::Placement.pointer(query('cursorpos'), query('monitors'))
  rescue Errno::ENOENT, JSON::ParserError
    nil
  end
end
