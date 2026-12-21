# frozen_string_literal: true

require 'test_helper'

describe Dotfiles::CaseRgb::Wire do
  describe '.packet' do
    it 'leads the payload with the magic, device, id and size' do
      assert_equal "ORGB\x02\0\0\0\x32\0\0\0\x01\0\0\0x".b,
                   Dotfiles::CaseRgb::Wire.packet(50, device: 2, payload: 'x'.b)
    end
  end

  describe '.u32' do
    it 'packs a little-endian u32' do
      assert_equal "\x01\x02\0\0".b, Dotfiles::CaseRgb::Wire.u32(513)
    end
  end

  describe '.string' do
    it 'leads a NUL-terminated string with its length' do
      assert_equal "\x03\0ab\0".b, Dotfiles::CaseRgb::Wire.string('ab')
    end
  end

  describe '.read_u16' do
    it 'reads a little-endian u16 at an offset' do
      assert_equal 513, Dotfiles::CaseRgb::Wire.read_u16("x\x01\x02".b, 1)
    end
  end

  describe '.read_u32' do
    it 'reads a little-endian u32 at an offset' do
      assert_equal 513, Dotfiles::CaseRgb::Wire.read_u32("x\x01\x02\0\0".b, 1)
    end
  end

  describe '.read_string' do
    it 'gives the string and the offset after it' do
      assert_equal ['ab', 6], Dotfiles::CaseRgb::Wire.read_string("x\x03\0ab\0".b, 1)
    end
  end

  describe '.color' do
    it 'puts red in the low byte' do
      assert_equal 0x8000FF, Dotfiles::CaseRgb::Wire.color('FF0080')
    end
  end

  describe '.hex' do
    it 'reads red from the low byte' do
      assert_equal 'FF0080', Dotfiles::CaseRgb::Wire.hex(0x8000FF)
    end
  end
end
