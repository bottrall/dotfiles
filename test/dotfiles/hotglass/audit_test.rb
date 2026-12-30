# frozen_string_literal: true

require 'test_helper'
require 'support/hotglass_tokens'

describe Dotfiles::Hotglass::Audit do
  def check(pass: true)
    Dotfiles::Hotglass::Audit::Check.new(
      surface: 'window',
      backdrop: 'black',
      role: 'primary',
      ratio: 18.4321,
      min: 4.5,
      pass:
    )
  end

  describe '.checks' do
    it 'checks every role over every backdrop of every surface' do
      assert_equal(8, Dotfiles::Hotglass::Audit.checks(HotglassTokens.tokens).count { it.surface == 'window' })
    end

    it 'checks every role of a faded window over every backdrop' do
      assert_equal(4, Dotfiles::Hotglass::Audit.checks(HotglassTokens.tokens).count { it.surface == 'fade' })
    end

    it 'fades the text along with the ground' do
      accent = Dotfiles::Hotglass::Audit.checks(HotglassTokens.tokens).find { it.surface == 'fade' && it.role == 'accent' }

      assert_in_delta Dotfiles::Hotglass::ColorMath.contrast('E64A9A', '000000'), accent.ratio
    end

    it 'measures the accent as it is, whatever the ground' do
      accent = Dotfiles::Hotglass::Audit.checks(HotglassTokens.tokens).find { it.role == 'accent' }

      assert_in_delta Dotfiles::Hotglass::ColorMath.contrast('FF52AB', '000000'), accent.ratio
    end

    it 'fails a role below its minimum' do
      checks = Dotfiles::Hotglass::Audit.checks(HotglassTokens.tokens(minimum: 30))

      refute checks.find { it.role == 'primary' }.pass
    end
  end

  describe '.table' do
    it 'lines up each check with its ratio, minimum and verdict' do
      assert_equal '  window   over black  primary    18.43  (min 4.5)  ok', Dotfiles::Hotglass::Audit.table([check])
    end

    it 'marks a failed check' do
      assert Dotfiles::Hotglass::Audit.table([check(pass: false)]).end_with?('FAIL')
    end
  end
end
