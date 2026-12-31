# typed: strict
# frozen_string_literal: true

module Soren
  module Parsers
    class Response
      class StatusLine
        #: (String status_line) -> void
        def initialize(status_line)
          @status_line = status_line #: String
        end

        #: -> Hash[Symbol, untyped]
        def parse
          status_line_match = @status_line.match(%r{\A(HTTP/\d+\.\d+)\s+(\d{3})(?:\s+(.*))?\z})
          unless status_line_match
            raise Soren::Error::ParseError, 'invalid HTTP status line'
          end

          {
            version: status_line_match[1],
            code:    status_line_match[2].to_i,
            message: status_line_match[3].to_s.strip,
          }
        end
      end
    end
  end
end
