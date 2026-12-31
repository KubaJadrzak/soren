# typed: strict
# frozen_string_literal: true

require_relative '../../../test_helper'
require_relative '../../../../lib/soren/types/connection/host'

module Soren
  module Types
    module Connection
      class HostTest < Minitest::Test
        #: -> void
        def test_valid_hostname
          host = Host.new('example.com')
          assert_equal 'example.com', host.to_s
        end

        #: -> void
        def test_valid_ipv4
          host = Host.new('8.8.8.8')
          assert_equal '8.8.8.8', host.to_s
        end

        #: -> void
        def test_valid_ipv6
          host = Host.new('2001:4860:4860::8888')
          assert_equal '2001:4860:4860::8888', host.to_s
        end

        #: -> void
        def test_empty_string
          error = assert_raises(Soren::Error::ArgumentError) { Host.new('') }
          assert_match(/host must be a valid, non-empty String/, error.message)
        end

        #: -> void
        def test_whitespace_string
          error = assert_raises(Soren::Error::ArgumentError) { Host.new('   ') }
          assert_match(/host must be a valid, non-empty String/, error.message)
        end

        #: -> void
        def test_invalid_encoding
          error = assert_raises(Soren::Error::ArgumentError) { Host.new("\xFFexample.com") }
          assert_match(/host must be a valid, non-empty String/, error.message)
        end

        #: -> void
        def test_missing_host
          error = assert_raises(Soren::Error::ArgumentError) { Host.new(nil) }
          assert_match(/host must be a valid, non-empty String/, error.message)
        end

        #: -> void
        def test_line_break_at_the_end
          error = assert_raises(Soren::Error::ArgumentError) { Host.new("example.com\n") }
          assert_match(/invalid host/, error.message)
        end

        #: -> void
        def test_invalid_format
          error = assert_raises(Soren::Error::ArgumentError) { Host.new('!invalid_host#') }
          assert_match(/invalid host/, error.message)
        end

        #: -> void
        def test_accepts_host_that_cannot_be_resolved
          host = Host.new('no-such-host-1234.invalid')
          assert_equal 'no-such-host-1234.invalid', host.to_s
        end

        #: -> void
        def test_accepts_underscore
          host = Host.new('my_service')
          assert_equal 'my_service', host.to_s
        end

        #: -> void
        def test_accepts_uppercase_letters
          host = Host.new('Example.COM')
          assert_equal 'Example.COM', host.to_s
        end

        #: -> void
        def test_to_http_wraps_ipv6_address_in_brackets
          assert_equal '[2001:4860:4860::8888]', Host.new('2001:4860:4860::8888').to_http
          assert_equal '8.8.8.8', Host.new('8.8.8.8').to_http
          assert_equal 'example.com', Host.new('example.com').to_http
        end

        #: -> void
        def test_ip_address_tells_addresses_from_names
          assert_equal true, Host.new('8.8.8.8').ip_address?
          assert_equal true, Host.new('2001:4860:4860::8888').ip_address?
          assert_equal false, Host.new('example.com').ip_address?
        end
      end
    end
  end
end
