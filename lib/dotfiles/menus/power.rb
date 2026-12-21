# frozen_string_literal: true

module Dotfiles::Menus::Power
  Confirm = Data.define(
    :verb, #: String
    :detail #: String
  )

  Action = Data.define(
    :glyph, #: String
    :label, #: String
    :argv, #: Array[String]
    :confirm #: Confirm?
  )

  ACTIONS = [
    Action.new(glyph: "\u{F033E}", label: 'Lock', argv: %w[loginctl lock-session], confirm: nil),
    Action.new(glyph: "\u{F0904}", label: 'Suspend', argv: %w[systemctl suspend], confirm: nil),
    :separator,
    Action.new(
      glyph: "\u{F0343}",
      label: 'Log out…',
      argv: ['hyprctl', 'eval', 'hl.dispatch(hl.dsp.exit())'],
      confirm: Confirm.new(verb: 'Log out', detail: 'Open apps will be closed.')
    ),
    Action.new(
      glyph: "\u{F0709}",
      label: 'Restart…',
      argv: %w[systemctl reboot],
      confirm: Confirm.new(verb: 'Restart', detail: 'Open apps will be closed.')
    ),
    Action.new(
      glyph: "\u{F0425}",
      label: 'Shut down…',
      argv: %w[systemctl poweroff],
      confirm: Confirm.new(verb: 'Shut down', detail: 'Open apps will be closed.')
    )
  ].freeze #: Array[Action | :separator]

  extend self

  # @rbs proc_uptime: String
  # @rbs return: Float
  def uptime(proc_uptime) = proc_uptime.split.first.to_f

  # @rbs seconds: Float
  # @rbs return: String
  def uptime_text(seconds)
    hours, rest = seconds.to_i.divmod(3600)
    days, hours = hours.divmod(24)
    parts = [("#{days} d" if days.positive?), ("#{hours} h" if hours.positive?), "#{rest / 60} min"].compact
    "Up #{parts.join(' ')}"
  end
end
