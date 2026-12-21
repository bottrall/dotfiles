# frozen_string_literal: true

require 'test_helper'
require 'date'

describe Dotfiles::Menus::Calendar do
  describe '.days_in_year' do
    it 'counts a leap day' do
      assert_equal 366, Dotfiles::Menus::Calendar.days_in_year(2028)
    end
  end

  describe '.header_lines' do
    it 'calls the current day today and names its weekday in the title' do
      day = Date.new(2026, 12, 20)

      assert_equal ['Today', 'Sunday 20 December 2026', 'Week 51 · Day 354 of 365'],
                   Dotfiles::Menus::Calendar.header_lines(day, day)
    end

    it 'names the weekday above any other day' do
      lines = Dotfiles::Menus::Calendar.header_lines(Date.new(2026, 12, 25), Date.new(2026, 12, 20))

      assert_equal ['Friday', '25 December 2026'], lines.first(2)
    end
  end
end
