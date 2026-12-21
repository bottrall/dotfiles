#!/usr/bin/env ruby
# frozen_string_literal: true

require File.expand_path('../../../boot', File.realpath(__dir__))
require 'socket'

connect = lambda do |&use|
  Socket.tcp(Dotfiles::CaseRgb::HOST, Dotfiles::CaseRgb::PORT, connect_timeout: Dotfiles::CaseRgb::TIMEOUT) do |sock|
    sock.timeout = Dotfiles::CaseRgb::TIMEOUT
    use.call(sock)
  end
end
restart = -> { system('systemctl', '--user', 'restart', 'openrgb.service') }
exit Dotfiles::CaseRgb.main(
  ARGV, connect:, restart:, sleeper: Kernel.method(:sleep), stdout: $stdout, stderr: $stderr
)
