# frozen_string_literal: true

module Dotfiles::Menus::Placement
  Monitor = Data.define(
    :left, #: Integer
    :top, #: Integer
    :width, #: Integer
    :height #: Integer
  )

  Pointer = Data.define(
    :left, #: Integer
    :monitor_width #: Integer
  )

  extend self

  # @rbs pointer_left: Integer
  # @rbs monitor_width: Integer
  # @rbs width: Integer
  # @rbs edge: Integer
  # @rbs return: Integer
  def left_margin(pointer_left, monitor_width, width, edge)
    (pointer_left - (width / 2.0)).round.clamp(edge, [monitor_width - width - edge, edge].max)
  end

  # @rbs raw: Hash[String, untyped]
  # @rbs return: Monitor
  def monitor(raw)
    scale = raw.fetch('scale').to_f
    Monitor.new(
      left: raw.fetch('x'),
      top: raw.fetch('y'),
      width: (raw.fetch('width') / scale).round,
      height: (raw.fetch('height') / scale).round
    )
  end

  # @rbs monitors: Array[Monitor]
  # @rbs left: Integer
  # @rbs top: Integer
  # @rbs return: Monitor?
  def monitor_at(monitors, left, top)
    monitors.find do |monitor|
      left.between?(monitor.left, monitor.left + monitor.width - 1) &&
        top.between?(monitor.top, monitor.top + monitor.height - 1)
    end
  end

  # @rbs cursor: untyped
  # @rbs monitors: untyped
  # @rbs return: Pointer?
  def pointer(cursor, monitors)
    left = cursor.fetch('x')
    found = monitor_at(monitors.map { monitor(it) }, left, cursor.fetch('y'))
    found && Pointer.new(left: left - found.left, monitor_width: found.width)
  rescue KeyError, TypeError, NoMethodError
    nil
  end
end
