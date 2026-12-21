# frozen_string_literal: true

D = Steep::Diagnostic

target :lib do
  signature 'sig/generated'
  signature 'sig/manual'
  signature 'sig/_private'

  check 'lib'

  collection_config 'rbs_collection.yaml'

  library 'date'
  library 'erb'
  library 'fileutils'
  library 'psych'
  library 'json'
  library 'net-http'
  library 'openssl'
  library 'socket'
  library 'time'
  library 'uri'
  library 'yaml'

  configure_code_diagnostics(D::Ruby.all_error)
end
