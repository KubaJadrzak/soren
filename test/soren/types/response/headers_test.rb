# typed: strict
# frozen_string_literal: true

require_relative '../../../test_helper'
require_relative '../../../../lib/soren/types/response/headers'

module Soren
  module Types
    module Response
      class HeadersTest < Minitest::Test
        #: -> void
        def test_accepts_valid_hash_with_array_values
          headers = Headers.new({ 'Content-Type' => ['application/json'] })

          assert_equal({ 'content-type' => ['application/json'] }, headers.to_h)
        end

        #: -> void
        def test_get_all_returns_all_values_for_key
          headers = Headers.new({ 'Set-Cookie' => ['a=1', 'b=2'] })

          assert_equal ['a=1', 'b=2'], headers.get_all('set-cookie')
        end

        #: -> void
        def test_get_all_ignores_the_case_of_the_key
          headers = Headers.new({ 'content-type' => ['text/plain'] })

          assert_equal ['text/plain'], headers.get_all('Content-Type')
        end

        #: -> void
        def test_get_all_returns_empty_array_for_missing_key
          headers = Headers.new({ 'content-type' => ['application/json'] })

          assert_equal [], headers.get_all('x-missing')
        end

        #: -> void
        def test_content_length_returns_integer
          headers = Headers.new({ 'content-length' => ['42'] })

          assert_equal 42, headers.content_length
        end

        #: -> void
        def test_content_length_returns_nil_when_header_is_missing
          headers = Headers.new({})

          assert_nil headers.content_length
        end

        #: -> void
        def test_content_length_rejects_invalid_value
          headers = Headers.new({ 'content-length' => ['abc'] })

          error = assert_raises(Soren::Error::ParseError) { headers.content_length }

          assert_equal 'invalid Content-Length', error.message
        end

        #: -> void
        def test_content_length_accepts_repeated_equal_values
          headers = Headers.new({ 'content-length' => ['42', '42, 42'] })

          assert_equal 42, headers.content_length
        end

        #: -> void
        def test_content_length_rejects_different_values
          headers = Headers.new({ 'content-length' => %w[2 5] })

          error = assert_raises(Soren::Error::ParseError) { headers.content_length }

          assert_equal 'invalid Content-Length', error.message
        end

        #: -> void
        def test_content_length_rejects_empty_value
          headers = Headers.new({ 'content-length' => [''] })

          error = assert_raises(Soren::Error::ParseError) { headers.content_length }

          assert_equal 'invalid Content-Length', error.message
        end

        #: -> void
        def test_content_length_rejects_a_sign
          headers = Headers.new({ 'content-length' => ['+5'] })

          error = assert_raises(Soren::Error::ParseError) { headers.content_length }

          assert_equal 'invalid Content-Length', error.message
        end

        #: -> void
        def test_chunked_is_true_when_transfer_encoding_contains_chunked
          headers = Headers.new({ 'transfer-encoding' => ['gzip, chunked'] })

          assert_equal true, headers.chunked?
        end

        #: -> void
        def test_chunked_is_true_when_second_transfer_encoding_header_is_chunked
          headers = Headers.new({ 'transfer-encoding' => %w[gzip chunked] })

          assert_equal true, headers.chunked?
        end

        #: -> void
        def test_merges_keys_that_differ_in_case
          headers = Headers.new({ 'Set-Cookie' => ['a=1'], 'set-cookie' => ['b=2'] })

          assert_equal({ 'set-cookie' => ['a=1', 'b=2'] }, headers.to_h)
        end

        #: -> void
        def test_chunked_is_false_when_chunked_not_present
          headers = Headers.new({ 'transfer-encoding' => ['gzip'] })

          assert_equal false, headers.chunked?
        end

        #: -> void
        def test_content_encodings_parses_and_normalizes_multiple_values
          headers = Headers.new({ 'Content-Encoding' => ['gzip, deflate', 'identity'] })

          assert_equal %w[gzip deflate], headers.content_encodings
        end

        #: -> void
        def test_content_encodings_skips_empty_values
          headers = Headers.new({ 'content-encoding' => ['gzip, ', ''] })

          assert_equal ['gzip'], headers.content_encodings
        end

        #: -> void
        def test_rejects_non_array_values
          error = assert_raises(Soren::Error::ParseError) { Headers.new({ 'content-length' => '10' }) }

          assert_equal 'headers must be a Hash[String, Array[String]]', error.message
        end

        #: -> void
        def test_rejects_array_with_non_string_entries
          error = assert_raises(Soren::Error::ParseError) { Headers.new({ 'content-length' => [10] }) }

          assert_equal 'headers must be a Hash[String, Array[String]]', error.message
        end
      end
    end
  end
end
