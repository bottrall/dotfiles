# frozen_string_literal: true

require 'date'

module CalendarMenu
  extend self

  def to_date(date_time) = Date.new(date_time.year, date_time.month, date_time.day_of_month)

  def build(app, offset:, today: Date.today, **)
    MenuUI.dropdown(app, width: 360, offset:).tap do |window|
      header, labels = MenuUI.header('', '', '')
      calendar = Gtk::Calendar.new
      refresh = lambda do
        lines = Dotfiles::Menus::Calendar.header_lines(to_date(calendar.date), today)
        lines.zip(labels).each { |text, label| label.text = text }
      end
      calendar.signal_connect('day-selected') { refresh.call }
      window.child = MenuUI.vbox(header, calendar)
      refresh.call
    end
  end
end
