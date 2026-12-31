# typed: strict
# frozen_string_literal: true

require_relative 'types/response/code'
require_relative 'types/response/message'
require_relative 'types/response/version'
require_relative 'types/response/headers'
require_relative 'types/response/body'

module Soren
  class Response

    #: (version: Types::Response::Version, code: Types::Response::Code, message: Types::Response::Message, headers: Types::Response::Headers, body: Types::Response::Body) -> void
    def initialize(version:, code:, message:, headers:, body:)
      @version = version
      @code = code
      @message = message
      @headers = headers
      @body = body
    end

    #: -> Integer
    def code
      @code.to_i
    end

    #: -> String
    def message
      @message.to_s
    end

    #: -> String
    def version
      @version.to_s
    end

    #: -> Hash[String, Array[String]]
    def headers
      @headers.to_h
    end

    #: -> String
    def body
      @body.to_s
    end

    class << self
      #: (code: Integer, message: String, version: String, headers: Hash[String, Array[String]], body: String) -> Soren::Response
      def from_parts(code:, message:, version:, headers:, body:)
        new(
          version: Types::Response::Version.new("HTTP/#{version}"),
          code:    Types::Response::Code.new(code),
          message: Types::Response::Message.new(message),
          headers: Types::Response::Headers.new(headers),
          body:    Types::Response::Body.new(body),
        )
      end
    end
  end
end
