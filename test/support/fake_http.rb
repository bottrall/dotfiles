# frozen_string_literal: true

class FakeHttp
  Response = Data.define(:code, :body)

  attr_reader :requests

  def self.answering(code, body) = new(-> { Response.new(code:, body:) })

  def self.failing(error) = new(-> { raise error })

  def initialize(answer)
    @answer = answer
    @requests = []
  end

  def get_response(uri, headers)
    @requests << [uri, headers]
    @answer.call
  end
end
