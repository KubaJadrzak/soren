# typed: strict
# frozen_string_literal: true

require_relative '../../test_helper'
require_relative '../../../lib/soren/parsers/response'
require 'stringio'

module Soren
  module Parsers
    class Response
      class ResponseTest < Minitest::Test
        #: -> void
        def test_parses_response_into_status_line_headers_and_body
          raw_response = [
            'HTTP/1.1 200 OK',
            'Content-Type: text/plain',
            'Content-Length: 5',
            '',
            'hello',
          ].join("\r\n")

          response = Response.new(Soren::Socket::Reader.new(StringIO.new(raw_response), deadline: Soren::Deadline.start(5.0))).parse

          assert_equal 'HTTP/1.1', response.version
          assert_equal 200, response.code
          assert_equal 'OK', response.message
          assert_equal({ 'content-type' => ['text/plain'], 'content-length' => ['5'] }, response.headers)
          assert_equal 'hello', response.body
        end

        #: -> void
        def test_raises_parse_error_for_invalid_status_line
          error = assert_raises(Soren::Error::ParseError) do
            Response.new(Soren::Socket::Reader.new(StringIO.new("INVALID\r\n\r\n"), deadline: Soren::Deadline.start(5.0))).parse
          end

          assert_equal 'invalid HTTP status line', error.message
        end

        #: -> void
        def test_raises_read_error_when_response_is_empty
          error = assert_raises(Soren::Error::ReadError) { Response.new(Soren::Socket::Reader.new(StringIO.new(''), deadline: Soren::Deadline.start(5.0))).parse }

          assert_equal 'unexpected EOF while reading', error.message
        end

        #: -> void
        def test_raises_read_error_when_response_ends_inside_the_headers
          error = assert_raises(Soren::Error::ReadError) { Response.new(Soren::Socket::Reader.new(StringIO.new("HTTP/1.1 200 OK\r\nConnection: close\r\n"), deadline: Soren::Deadline.start(5.0))).parse }

          assert_equal 'unexpected EOF while reading', error.message
        end

        #: -> void
        def test_parses_response_with_no_reason_phrase
          raw_response = "HTTP/1.1 200\r\nContent-Length: 0\r\n\r\n"

          response = Response.new(Soren::Socket::Reader.new(StringIO.new(raw_response), deadline: Soren::Deadline.start(5.0))).parse

          assert_equal 200, response.code
          assert_equal '', response.message
        end

        #: -> void
        def test_skips_100_continue_and_parses_final_response
          raw_response = [
            'HTTP/1.1 100 Continue',
            '',
            'HTTP/1.1 200 OK',
            'Content-Length: 2',
            '',
            'ok',
          ].join("\r\n")

          response = Response.new(Soren::Socket::Reader.new(StringIO.new(raw_response), deadline: Soren::Deadline.start(5.0))).parse

          assert_equal 200, response.code
          assert_equal 'ok', response.body
        end

        #: -> void
        def test_skips_informational_response_with_headers
          raw_response = [
            'HTTP/1.1 103 Early Hints',
            'Link: </style.css>',
            '',
            'HTTP/1.1 200 OK',
            'Content-Length: 2',
            '',
            'ok',
          ].join("\r\n")

          response = Response.new(Soren::Socket::Reader.new(StringIO.new(raw_response), deadline: Soren::Deadline.start(5.0))).parse

          assert_equal 200, response.code
          assert_equal({ 'content-length' => ['2'] }, response.headers)
        end

        #: -> void
        def test_joins_header_that_continues_on_the_next_line
          raw_response = "HTTP/1.1 200 OK\r\nX-Note: first\r\n  time: 10:20\r\n\tlast\r\nContent-Length: 0\r\n\r\n"

          response = Response.new(Soren::Socket::Reader.new(StringIO.new(raw_response), deadline: Soren::Deadline.start(5.0))).parse

          assert_equal({ 'x-note' => ['first time: 10:20 last'], 'content-length' => ['0'] }, response.headers)
        end

        #: -> void
        def test_raises_protocol_error_for_unsupported_encoding
          raw_response = [
            'HTTP/1.1 200 OK',
            'Content-Length: 5',
            'Content-Encoding: br',
            '',
            'hello',
          ].join("\r\n")

          error = assert_raises(Soren::Error::ProtocolError) do
            Response.new(Soren::Socket::Reader.new(StringIO.new(raw_response), deadline: Soren::Deadline.start(5.0))).parse
          end

          assert_equal 'unsupported content-encoding: br', error.message
        end
      end
    end
  end
end
