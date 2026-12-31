# typed: strict
# frozen_string_literal: true

require_relative '../../../test_helper'
require_relative '../../../../lib/soren/types/request/headers'

module Soren
  module Types
    module Request
      class HeadersTest < Minitest::Test
        #: -> void
        def test_stores_valid_hash
          headers = Headers.new({ 'Accept' => 'application/json' })

          assert_equal({ 'Accept' => 'application/json' }, headers.to_h)
        end

        #: -> void
        def test_accepts_empty_hash
          headers = Headers.new({})

          assert_equal({}, headers.to_h)
        end

        #: -> void
        def test_accepts_hash_with_multiple_headers
          headers = Headers.new({ 'Accept' => 'application/json', 'Authorization' => 'Bearer token' })

          assert_equal({ 'Accept' => 'application/json', 'Authorization' => 'Bearer token' }, headers.to_h)
        end

        #: -> void
        def test_to_http_adds_default_headers
          headers = Headers.new({ 'Accept' => 'application/json' })

          assert_equal(
            ['Host: example.com', "User-Agent: soren/#{Soren::VERSION}", 'Connection: close', 'Content-Length: 5', 'Accept: application/json'],
            headers.to_http(host: 'example.com', content_length: 5),
          )
        end

        #: -> void
        def test_to_http_keeps_given_values_of_default_headers
          headers = Headers.new({ 'host' => 'api.example.com', 'USER-AGENT' => 'app', 'connection' => 'keep-alive', 'content-length' => '9' })

          assert_equal(
            ['host: api.example.com', 'USER-AGENT: app', 'connection: keep-alive', 'content-length: 9'],
            headers.to_http(host: 'example.com', content_length: 5),
          )
        end

        #: -> void
        def test_to_http_adds_no_content_length_when_transfer_encoding_is_given
          headers = Headers.new({ 'Transfer-Encoding' => 'chunked' })

          assert_equal(
            ['Host: example.com', "User-Agent: soren/#{Soren::VERSION}", 'Connection: close', 'Transfer-Encoding: chunked'],
            headers.to_http(host: 'example.com', content_length: 5),
          )
        end

        #: -> void
        def test_to_http_rejects_invalid_host
          headers = Headers.new({})
          error = assert_raises(Soren::Error::ArgumentError) { headers.to_http(host: '   ', content_length: nil) }

          assert_equal 'host must be a non-empty String', error.message
        end

        #: -> void
        def test_rejects_string
          error = assert_raises(Soren::Error::ArgumentError) { Headers.new('Accept: application/json') }

          assert_equal 'headers must be a Hash', error.message
        end

        #: -> void
        def test_rejects_nil
          error = assert_raises(Soren::Error::ArgumentError) { Headers.new(nil) }

          assert_equal 'headers must be a Hash', error.message
        end

        #: -> void
        def test_rejects_array
          error = assert_raises(Soren::Error::ArgumentError) { Headers.new([['Accept', 'application/json']]) }

          assert_equal 'headers must be a Hash', error.message
        end

        #: -> void
        def test_rejects_symbol_keys
          error = assert_raises(Soren::Error::ArgumentError) { Headers.new({ Accept: 'application/json' }) }

          assert_equal 'header keys and values must be Strings', error.message
        end

        #: -> void
        def test_rejects_non_string_values
          error = assert_raises(Soren::Error::ArgumentError) { Headers.new({ 'Accept' => 42 }) }

          assert_equal 'header keys and values must be Strings', error.message
        end

        #: -> void
        def test_rejects_line_break_in_value
          error = assert_raises(Soren::Error::ArgumentError) { Headers.new({ 'X-Name' => "a\nX-Injected: yes" }) }

          assert_equal 'header values must not contain line breaks', error.message
        end

        #: -> void
        def test_rejects_carriage_return_in_value
          error = assert_raises(Soren::Error::ArgumentError) { Headers.new({ 'X-Name' => "a\rb" }) }

          assert_equal 'header values must not contain line breaks', error.message
        end

        #: -> void
        def test_rejects_line_break_in_key
          error = assert_raises(Soren::Error::ArgumentError) { Headers.new({ "X-Name: a\nX-Injected" => 'yes' }) }

          assert_equal 'header keys must be valid header names', error.message
        end

        #: -> void
        def test_rejects_key_that_is_not_a_header_name
          error = assert_raises(Soren::Error::ArgumentError) { Headers.new({ 'X-Name: a' => 'yes' }) }

          assert_equal 'header keys must be valid header names', error.message
        end

        #: -> void
        def test_rejects_key_with_invalid_encoding
          error = assert_raises(Soren::Error::ArgumentError) { Headers.new({ "X-\xFF" => 'yes' }) }

          assert_equal 'header keys must be valid header names', error.message
        end

        #: -> void
        def test_ignores_later_changes_to_the_given_hash
          given_headers = { 'Accept' => 'application/json' }
          headers = Headers.new(given_headers)

          given_headers['X-Name'] = "a\r\nX-Injected: yes"

          assert_equal({ 'Accept' => 'application/json' }, headers.to_h)
        end
      end
    end
  end
end
