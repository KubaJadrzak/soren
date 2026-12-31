# typed: strict
# frozen_string_literal: true

require_relative '../../../test_helper'
require_relative '../../../../lib/soren/parsers/response/headers'

module Soren
  module Parsers
    class Response
      class HeadersTest < Minitest::Test
        #: -> void
        def test_parses_and_normalizes_headers
          lines = [
            'Content-Type: text/plain',
            'Set-Cookie: a=1',
            'set-cookie: b=2',
          ]

          parsed = Soren::Parsers::Response::Headers.new(lines).parse

          assert_equal({ 'content-type' => ['text/plain'], 'set-cookie' => ['a=1', 'b=2'] }, parsed)
        end

        #: -> void
        def test_rejects_invalid_header_line
          error = assert_raises(Soren::Error::ParseError) { Soren::Parsers::Response::Headers.new(['InvalidHeader']).parse }

          assert_equal 'invalid HTTP header line', error.message
        end

        #: -> void
        def test_keeps_colons_in_value
          parsed = Soren::Parsers::Response::Headers.new(['Location: https://example.com:8080/users']).parse

          assert_equal({ 'location' => ['https://example.com:8080/users'] }, parsed)
        end

        #: -> void
        def test_strips_spaces_around_key_and_value
          parsed = Soren::Parsers::Response::Headers.new([' Content-Type :  text/plain ']).parse

          assert_equal({ 'content-type' => ['text/plain'] }, parsed)
        end
      end
    end
  end
end
