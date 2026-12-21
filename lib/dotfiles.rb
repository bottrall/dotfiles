# frozen_string_literal: true

require 'zeitwerk'

lib = __dir__ #: String
loader = Zeitwerk::Loader.new
loader.push_dir(lib)
loader.setup

module Dotfiles
end
