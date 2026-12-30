# frozen_string_literal: true

module Dotfiles::Hotglass::Audit
  ROLES = %w[primary secondary tertiary accent].freeze #: Array[String]

  Check = Data.define(
    :surface, #: String
    :backdrop, #: String
    :role, #: String
    :ratio, #: Float
    :min, #: Float
    :pass #: bool
  )

  extend self

  # @rbs tokens: Hash[String, untyped]
  # @rbs return: Array[Check]
  def checks(tokens) = surface_checks(tokens) + fade_checks(tokens)

  # @rbs checks: Array[Check]
  # @rbs return: String
  def table(checks)
    checks.map do |check|
      format(
        '  %<surface>-8s over %<backdrop>-6s %<role>-10s %<ratio>5.2f  (min %<min>.1f)  %<verdict>s',
        surface: check.surface,
        backdrop: check.backdrop,
        role: check.role,
        ratio: check.ratio,
        min: check.min,
        verdict: check.pass ? 'ok' : 'FAIL'
      )
    end.join("\n")
  end

  private

  # @rbs tokens: Hash[String, untyped]
  # @rbs return: Array[Check]
  def surface_checks(tokens)
    check = tokens.fetch('check')
    check.fetch('surfaces').flat_map do |surface, backdrops|
      backdrops.flat_map do |backdrop|
        ground = Dotfiles::Hotglass::ColorMath.over(
          Dotfiles::Hotglass::BLACK,
          tokens.fetch('surface').fetch(surface),
          check.fetch('backdrops').fetch(backdrop)
        )
        ROLES.map { |role| measure(tokens, surface, backdrop, role, ink(tokens, role, ground), ground) }
      end
    end
  end

  # @rbs tokens: Hash[String, untyped]
  # @rbs return: Array[Check]
  def fade_checks(tokens)
    fade = tokens.fetch('elevation').fetch('window').fetch('fade')
    check = tokens.fetch('check')
    check.fetch('fade').flat_map do |backdrop|
      faded = ->(color) { Dotfiles::Hotglass::ColorMath.over(color, fade, check.fetch('backdrops').fetch(backdrop)) }
      ROLES.map do |role|
        text = ink(tokens, role, Dotfiles::Hotglass::BLACK)
        measure(tokens, 'fade', backdrop, role, faded.call(text), faded.call(Dotfiles::Hotglass::BLACK))
      end
    end
  end

  # @rbs tokens: Hash[String, untyped]
  # @rbs surface: String
  # @rbs backdrop: String
  # @rbs role: String
  # @rbs text: String
  # @rbs ground: String
  # @rbs return: Check
  def measure(tokens, surface, backdrop, role, text, ground)
    ratio = Dotfiles::Hotglass::ColorMath.contrast(text, ground)
    min = tokens.fetch('check').fetch('minimum').fetch(role)
    Check.new(surface:, backdrop:, role:, ratio:, min:, pass: ratio >= min)
  end

  # @rbs tokens: Hash[String, untyped]
  # @rbs role: String
  # @rbs ground: String
  # @rbs return: String
  def ink(tokens, role, ground)
    return tokens.fetch('accent').fetch('base') if role == 'accent'

    Dotfiles::Hotglass::ColorMath.over(Dotfiles::Hotglass::WHITE, tokens.fetch('text').fetch(role), ground)
  end
end
