# frozen_string_literal: true

require 'test_helper'
require 'support/hotglass_tokens'

describe Dotfiles::Hotglass::Context do
  let(:context) { Dotfiles::Hotglass::Context.new(tokens: HotglassTokens.tokens, colors: HotglassTokens.colors) }

  describe '#t' do
    it 'exposes the raw tokens to templates' do
      assert_equal 12, context.t.fetch('grid')
    end
  end

  describe '#render' do
    it 'renders a template with the context helpers, trimming tag lines' do
      assert_equal "#FF52AB\n", context.render("<%- if true -%>\n<%= c(:accent) %>\n<%- end -%>\n")
    end
  end

  describe '#c' do
    it 'gives a token as CSS' do
      assert_equal 'rgba(255, 255, 255, 0.68)', context.c(:text_secondary)
    end
  end

  describe '#a' do
    it 'gives a token as RRGGBBAA' do
      assert_equal 'FFFFFFAD', context.a(:text_secondary)
    end
  end

  describe '#flat' do
    it 'gives a token flattened over black' do
      assert_equal '#ADADAD', context.flat(:text_secondary)
    end
  end

  describe '#css_color' do
    it 'writes any colour as CSS' do
      assert_equal 'rgba(255, 106, 77, 0.14)', context.css_color(['FF6A4D', 0.14])
    end
  end

  describe '#header' do
    it 'is the generated-file notice' do
      assert_equal Dotfiles::Hotglass::HEADER, context.header
    end
  end

  describe '#sp' do
    it 'refuses a value off the space scale' do
      assert_raises_with_message(ArgumentError, '6px is off the space scale [4, 8, 12]') { context.sp(6) }
    end

    it 'passes a value on the scale through' do
      assert_equal 8, context.sp(8)
    end
  end

  describe '#px' do
    it 'adds px to a space-scale value' do
      assert_equal '12px', context.px(12)
    end
  end

  describe '#size' do
    it 'gives a type step size' do
      assert_equal 17, context.size(:title)
    end
  end

  describe '#font' do
    it 'leaves out letter spacing without tracking' do
      assert_equal 'font-size: 14px; font-weight: 400;', context.font(:body)
    end

    it 'converts tracking from em to px' do
      assert_equal 'font-size: 17px; font-weight: 600; letter-spacing: -0.17px;', context.font(:title)
    end
  end

  describe '#ui_family' do
    it 'gives the UI face, the glyph face and a fallback' do
      assert_equal '"Adwaita Sans", "Nerd Propo", sans-serif', context.ui_family
    end
  end

  describe '#ui_name' do
    it 'gives the UI face' do
      assert_equal 'Adwaita Sans', context.ui_name
    end
  end

  describe '#mono_name' do
    it 'gives the monospace face' do
      assert_equal 'Nerd Mono', context.mono_name
    end
  end

  describe '#mono_size' do
    it 'gives the monospace size' do
      assert_equal 13, context.mono_size
    end
  end

  describe '#ms' do
    it 'gives a motion duration' do
      assert_equal '200ms', context.ms(:base)
    end
  end

  describe '#curve' do
    it 'gives a motion curve as a cubic bezier' do
      assert_equal 'cubic-bezier(0.2, 0, 0, 1)', context.curve(:enter)
    end
  end

  describe '#mark' do
    it 'gives the mark width' do
      assert_equal '2px', context.mark
    end
  end

  describe '#bar_mark' do
    it 'gives the bar mark width' do
      assert_equal '3px', context.bar_mark
    end
  end

  describe '#edge' do
    it 'gives the edge width' do
      assert_equal '1px', context.edge
    end
  end
end
