# frozen_string_literal: true

require 'socket'

module PowerMenu
  extend self

  def build(app, offset:, close:, **)
    MenuUI.dropdown(app, width: 300, offset:).tap do |window|
      uptime = Dotfiles::Menus::Power.uptime(File.read('/proc/uptime'))
      header, = MenuUI.header(
        'Power', "#{ENV.fetch('USER', 'you')} on #{Socket.gethostname}", Dotfiles::Menus::Power.uptime_text(uptime)
      )
      stack = Gtk::Stack.new
      stack.transition_type = :crossfade
      stack.transition_duration = 120
      run = lambda do |action|
        close.call
        MenuUI.spawn(*action.argv)
      end
      stack.add_named(actions(stack, run), 'list')
      stack.visible_child_name = 'list'
      window.child = MenuUI.vbox(header, stack)
    end
  end

  def actions(stack, run)
    rows = {}
    list = MenuUI.list do |row|
      action = rows[row]
      next unless action
      next run.call(action) unless action.confirm

      confirming(stack, action, run)
    end
    Dotfiles::Menus::Power::ACTIONS.each do |action|
      next list.append(MenuUI.separator_row) if action == :separator

      row = MenuUI.row(action.glyph, action.label)
      rows[row] = action
      list.append(row)
    end
    list
  end

  def confirming(stack, action, run)
    stack.remove(stack.get_child_by_name('confirm')) if stack.get_child_by_name('confirm')
    stack.add_named(confirm_for(stack, action, run), 'confirm')
    stack.visible_child_name = 'confirm'
  end

  def confirm_for(stack, action, run)
    confirm = action.confirm
    title = MenuUI.label("#{confirm.verb} now?", 'title')
    detail = MenuUI.label(confirm.detail, 'caption')
    cancel = MenuUI.button('Cancel', 'menu-button') { stack.visible_child_name = 'list' }
    go = MenuUI.button(confirm.verb, 'menu-button', 'danger') { run.call(action) }
    buttons = MenuUI.hbox(cancel, go, css: 'button-row')
    buttons.homogeneous = true
    MenuUI.vbox(MenuUI.vbox(title, detail, css: 'confirm'), buttons)
  end
end
