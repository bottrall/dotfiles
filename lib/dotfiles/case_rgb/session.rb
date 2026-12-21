# frozen_string_literal: true

module Dotfiles::CaseRgb::Session
  extend self

  # @rbs sock: ::Socket
  # @rbs color: Integer
  # @rbs return: Dotfiles::CaseRgb::result
  def apply(sock, color)
    sock.write(Dotfiles::CaseRgb::Wire.packet(Dotfiles::CaseRgb::SET_CLIENT_NAME, payload: Dotfiles::CaseRgb::Wire.string('case-rgb')))
    request(sock, Dotfiles::CaseRgb::REQUEST_PROTOCOL_VERSION, payload: Dotfiles::CaseRgb::Wire.u32(Dotfiles::CaseRgb::PROTOCOL))
    count = Dotfiles::CaseRgb::Wire.read_u32(request(sock, Dotfiles::CaseRgb::REQUEST_CONTROLLER_COUNT), 0)
    found = (0...count).lazy.map { located(sock, it) }.find { it.last.name.include?(Dotfiles::CaseRgb::DEVICE) }
    return [:error, "no #{Dotfiles::CaseRgb::DEVICE} among #{count} controllers"] unless found

    index, controller = found
    update(sock, index, controller, color)
  end

  # @rbs sock: ::Socket
  # @rbs index: Integer
  # @rbs return: Dotfiles::CaseRgb::Controller
  def fetch(sock, index)
    payload = Dotfiles::CaseRgb::Wire.u32(Dotfiles::CaseRgb::PROTOCOL)
    Dotfiles::CaseRgb::Description.parse(
      request(
        sock,
        Dotfiles::CaseRgb::REQUEST_CONTROLLER_DATA,
        device: index,
        payload:
      )
    )
  end

  private

  # @rbs sock: ::Socket
  # @rbs index: Integer
  # @rbs return: [Integer, Dotfiles::CaseRgb::Controller]
  def located(sock, index) = [index, fetch(sock, index)]

  # @rbs sock: ::Socket
  # @rbs index: Integer
  # @rbs controller: Dotfiles::CaseRgb::Controller
  # @rbs color: Integer
  # @rbs return: Dotfiles::CaseRgb::result
  def update(sock, index, controller, color)
    mode_index = controller.modes.index { it.name == Dotfiles::CaseRgb::MODE }
    return [:error, "#{controller.name} has no #{Dotfiles::CaseRgb::MODE} mode"] unless mode_index

    mode = Dotfiles::CaseRgb::Request.update_mode(mode_index, controller.modes.fetch(mode_index))
    leds = Dotfiles::CaseRgb::Request.update_leds(color, controller.colors.size)
    sock.write(Dotfiles::CaseRgb::Wire.packet(Dotfiles::CaseRgb::UPDATE_MODE, device: index, payload: mode))
    sock.write(Dotfiles::CaseRgb::Wire.packet(Dotfiles::CaseRgb::UPDATE_LEDS, device: index, payload: leds))
    Dotfiles::CaseRgb.verify(fetch(sock, index), mode_index, color)
  end

  # @rbs sock: ::Socket
  # @rbs id: Integer
  # @rbs device: Integer
  # @rbs payload: String
  # @rbs return: String
  def request(sock, id, device: 0, payload: ''.b)
    sock.write(Dotfiles::CaseRgb::Wire.packet(id, device:, payload:))
    header = sock.read(16).to_s
    raise EOFError, 'server closed the connection' unless header.bytesize == 16

    sock.read(Dotfiles::CaseRgb::Wire.read_u32(header, 12)).to_s
  end
end
