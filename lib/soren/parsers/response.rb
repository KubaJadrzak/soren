# typed: strict
# frozen_string_literal: true

require_relative 'response/status_line'
require_relative 'response/headers'
require_relative 'response/body'
require_relative '../types/response/version'
require_relative '../types/response/message'
require_relative '../types/response/headers'
require_relative '../types/response/body'
require_relative '../types/response/code'
require_relative '../response'
require_relative '../socket/reader'

module Soren
  module Parsers
    class Response
      #: (Soren::Socket::Reader reader) -> void
      def initialize(reader)
        @reader = reader #: Soren::Socket::Reader
      end

      #: -> Soren::Response
      def parse
        loop do
          status_line = StatusLine.new(read_line.strip).parse
          header_lines = read_header_lines

          code = Soren::Types::Response::Code.new(status_line[:code])
          next if code.skip_parsing?

          headers = Soren::Types::Response::Headers.new(Headers.new(header_lines).parse)
          body = Body.new(reader: @reader, headers: headers, code: code).parse

          return Soren::Response.new(
            version: Soren::Types::Response::Version.new(status_line[:version]),
            code:    code,
            message: Soren::Types::Response::Message.new(status_line[:message]),
            headers: headers,
            body:    Soren::Types::Response::Body.new(body),
          )
        end
      end

      private

      #: -> Array[String]
      def read_header_lines
        text = String.new
        until (line = read_line).strip.empty?
          text << line
        end

        # A line that starts with a space or a tab continues the header above it.
        text.gsub(/\r?\n[ \t]+/, ' ').lines.map(&:strip)
      end

      #: -> String
      def read_line
        line = @reader.read_line
        raise Soren::Error::ReadError, 'unexpected EOF while reading' if line.nil?

        line
      end
    end
  end
end
