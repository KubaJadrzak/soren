# typed: strict
# frozen_string_literal: true

require_relative '../test_helper'
require_relative '../../lib/soren/response'
require_relative '../../lib/soren/parsers/response'

module Soren
  class ResponseTest < Minitest::Test
    #: -> void
    def test_parses_version_status_headers_and_body
      raw_response = [
        'HTTP/1.1 404 Not Found',
        'Content-Type: text/plain',
        'Content-Length: 9',
        '',
        'not found',
      ].join("\r\n")

      response = Soren::Parsers::Response.new(Soren::Socket::Reader.new(StringIO.new(raw_response), deadline: Soren::Deadline.start(5.0))).parse

      assert_equal 'HTTP/1.1', response.version
      assert_equal 404, response.code
      assert_equal 'Not Found', response.message
      assert_equal({ 'content-type' => ['text/plain'], 'content-length' => ['9'] }, response.headers)
      assert_equal 'not found', response.body
    end

    #: -> void
    def test_merges_duplicate_headers_into_arrays
      raw_response = [
        'HTTP/1.1 200 OK',
        'Set-Cookie: a=1',
        'set-cookie: b=2',
        'Content-Length: 0',
        '',
        '',
      ].join("\r\n")

      response = Soren::Parsers::Response.new(Soren::Socket::Reader.new(StringIO.new(raw_response), deadline: Soren::Deadline.start(5.0))).parse

      assert_equal({ 'set-cookie' => ['a=1', 'b=2'], 'content-length' => ['0'] }, response.headers)
    end

    #: -> void
    def test_rejects_invalid_status_line
      error = assert_raises(Soren::Error::ParseError) do
        Soren::Parsers::Response.new(Soren::Socket::Reader.new(StringIO.new("INVALID\r\n\r\n"), deadline: Soren::Deadline.start(5.0))).parse
      end

      assert_equal 'invalid HTTP status line', error.message
    end

    #: -> void
    def test_rejects_invalid_header_line
      error = assert_raises(Soren::Error::ParseError) do
        Soren::Parsers::Response.new(Soren::Socket::Reader.new(StringIO.new("HTTP/1.1 200 OK\r\nInvalidHeader\r\n\r\n"), deadline: Soren::Deadline.start(5.0))).parse
      end

      assert_equal 'invalid HTTP header line', error.message
    end

    #: -> void
    def test_accepts_status_line_without_reason_phrase
      response = Soren::Parsers::Response.new(Soren::Socket::Reader.new(StringIO.new("HTTP/1.1 200\r\nContent-Length: 0\r\n\r\n"), deadline: Soren::Deadline.start(5.0))).parse

      assert_equal 200, response.code
      assert_equal '', response.message
    end

    #: -> void
    def test_from_parts_keeps_the_version
      response = Response.from_parts(code: 200, message: 'OK', version: '1.0', headers: {}, body: '')

      assert_equal 'HTTP/1.0', response.version
    end
  end
end
