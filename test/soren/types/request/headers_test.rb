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
        def test_to_http_includes_given_headers_and_host
          headers = Headers.new({ 'Accept' => 'application/json' })

          assert_equal ['Accept: application/json', 'Host: example.com'], headers.to_http(host: 'example.com')
        end

        #: -> void
        def test_to_http_does_not_duplicate_host
          headers = Headers.new({ 'Host' => 'api.example.com' })

          assert_equal ['Host: api.example.com'], headers.to_http(host: 'example.com')
        end

        #: -> void
        def test_to_http_rejects_invalid_host
          headers = Headers.new({})
          error = assert_raises(Soren::Error::ArgumentError) { headers.to_http(host: '   ') }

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
          error = assert_raises(Soren::Error::ArgumentError) { Headers.new({ 'X-Name' => "a\r\nX-Injected: yes" }) }

          assert_equal 'header keys and values must not contain line breaks', error.message
        end

        #: -> void
        def test_rejects_line_break_in_key
          error = assert_raises(Soren::Error::ArgumentError) { Headers.new({ "X-Name: a\nX-Injected" => 'yes' }) }

          assert_equal 'header keys and values must not contain line breaks', error.message
        end
      end
    end
  end
end
