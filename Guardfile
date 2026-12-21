# frozen_string_literal: true

guard :shell do
  watch(%r{^lib/.*\.rb$}) do
    system('bin/generate')
  end
end
