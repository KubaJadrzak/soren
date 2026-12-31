# typed: strict
# frozen_string_literal: true

require_relative '../../decoders/gzip'
require_relative '../../decoders/deflate'
require_relative '../../socket/reader'
require_relative '../../types/response/code'

module Soren
  module Parsers
    class Response
      class Body
        #: (reader: Soren::Socket::Reader, headers: Soren::Types::Response::Headers, code: Soren::Types::Response::Code) -> void
        def initialize(reader:, headers:, code:)
          @reader = reader #: Soren::Socket::Reader
          @headers = headers #: Soren::Types::Response::Headers
          @code = code #: Soren::Types::Response::Code
        end

        #: -> String
        def parse
          return '' if @code.no_body?

          decode_content_encodings(read_body)
        end

        private

        #: -> String
        def read_body
          return parse_chunked_body if @headers.chunked?

          content_length = @headers.content_length
          content_length ? @reader.read_exactly(content_length) : @reader.read_all
        end

        #: (String body) -> String
        def decode_content_encodings(body)
          decoded_body = body

          @headers.content_encodings.reverse_each do |encoding|
            decoded_body = case encoding
                           when 'gzip', 'x-gzip'
                             Soren::Decoders::Gzip.new(decoded_body).decode
                           when 'deflate'
                             Soren::Decoders::Deflate.new(decoded_body).decode
                           else
                             raise Soren::Error::ProtocolError, "unsupported content-encoding: #{encoding}"
                           end
          end

          decoded_body
        end

        #: -> String
        def parse_chunked_body
          body = String.new

          loop do
            chunk_size = read_chunk_size
            break if chunk_size.zero?

            body << @reader.read_exactly(chunk_size)
            @reader.read_exactly(2)
          end

          consume_chunked_trailers

          body
        end

        #: -> Integer
        def read_chunk_size
          line = @reader.read_line_with_terminator("\r\n")
          raise Soren::Error::ReadError, 'unexpected EOF while reading' if line.nil?

          chunk_size = line[/\A\h+(?=\s*(;|\r\n))/]
          raise Soren::Error::ParseError, 'invalid chunk size' if chunk_size.nil?

          chunk_size.to_i(16)
        end

        #: -> void
        def consume_chunked_trailers
          loop do
            line = @reader.read_line_with_terminator("\r\n")
            break if line.nil? || line.strip.empty?
          end
        end
      end
    end
  end
end
