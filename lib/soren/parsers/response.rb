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
require_relative '../socket/reader'
require_relative '../deadline'
require_relative '../defaults/options'

module Soren
  module Parsers
    class Response
      #: (untyped source, ?deadline: Deadline) -> void
      def initialize(source, deadline: Deadline.start(Soren::Defaults::Options::READ_TIMEOUT))
        @source = source #: untyped
        @deadline = deadline #: Deadline
      end

      #: -> Hash[Symbol, untyped]
      def parse
        reader = Soren::Socket::Reader.new(@source, deadline: @deadline)

        loop do
          status_line = read_line(reader)
          header_lines = read_header_lines(reader)
          parsed_status_line = Soren::Parsers::Response::StatusLine.new(status_line).parse

          code_object = Soren::Types::Response::Code.new(parsed_status_line[:code])
          next if code_object.skip_parsing?

          version_object = Soren::Types::Response::Version.new(parsed_status_line[:version])
          message_object = Soren::Types::Response::Message.new(parsed_status_line[:message])

          parsed_headers = Soren::Parsers::Response::Headers.new(header_lines).parse
          headers_object = Soren::Types::Response::Headers.new(parsed_headers)

          parsed_body = Soren::Parsers::Response::Body.new(
            reader:  reader,
            headers: headers_object,
            code:    code_object,
          ).parse
          body_object = Soren::Types::Response::Body.new(parsed_body)

          return {
            status_line: {
              version: version_object,
              code:    code_object,
              message: message_object,
            },
            headers:     headers_object,
            body:        body_object,
          }
        end
      end

      private

      #: (Soren::Socket::Reader reader) -> Array[String]
      def read_header_lines(reader)
        header_lines = [] #: Array[String]

        loop do
          line = read_line(reader)
          break if line.empty?

          header_lines << line
        end

        header_lines
      end

      #: (Soren::Socket::Reader reader) -> String
      def read_line(reader)
        line = reader.read_line
        raise Soren::Error::ReadError, 'unexpected EOF while reading' if line.nil?

        line.strip
      end
    end
  end
end
