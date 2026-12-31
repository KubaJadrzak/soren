# typed: strict
# frozen_string_literal: true

require 'resolv'

require_relative '../base'

module Soren
  module Types
    module Connection
      #: [Value = String]
      class Host < Base
        #: -> String
        def to_http
          ipv6_address? ? "[#{value}]" : value
        end

        #: -> bool
        def ip_address?
          value.match?(Resolv::IPv4::Regex) || ipv6_address?
        end

        private

        #: -> bool
        def ipv6_address?
          value.match?(Resolv::IPv6::Regex)
        end

        # @override
        #: (untyped host) -> String
        def validate(host)
          unless host.is_a?(String) && host.valid_encoding? && !host.strip.empty?
            raise Soren::Error::ArgumentError, 'host must be a valid, non-empty String'
          end

          unless host.match?(/\A[a-z0-9_\-.]+\z/i) || host.match?(Resolv::IPv6::Regex)
            raise Soren::Error::ArgumentError, 'invalid host'
          end

          host
        end
      end
    end
  end
end
