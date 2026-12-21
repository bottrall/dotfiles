# frozen_string_literal: true

require 'date'

module Dotfiles::Menus::Calendar
  extend self

  # @rbs year: Integer
  # @rbs return: Integer
  def days_in_year(year) = Date.new(year, 12, 31).yday

  # @rbs day: Date
  # @rbs today: Date
  # @rbs return: [String, String, String]
  def header_lines(day, today)
    overline = day == today ? 'Today' : day.strftime('%A')
    title = day == today ? day.strftime('%A %-d %B %Y') : day.strftime('%-d %B %Y')
    [overline, title, "Week #{day.cweek} · Day #{day.yday} of #{days_in_year(day.year)}"]
  end
end
