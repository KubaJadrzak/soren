# typed: strict
# frozen_string_literal: true

require_relative '../base'

module Soren
  module Types
    module Request
      #: [Value = Hash[String, String]]
      class Headers < Base
        NAME = /\A[\w!#$%&'*+\-.^`|~]+\z/

        #: -> Hash[String, String]
        def to_h = value

        #: (host: String, content_length: Integer?) -> Array[String]
        def to_http(host:, content_length:)
          raise Soren::Error::ArgumentError, 'host must be a non-empty String' if host.strip.empty?

          defaults = { 'Host' => host, 'User-Agent' => "soren/#{Soren::VERSION}", 'Connection' => 'close' }
          defaults['Content-Length'] = content_length.to_s if content_length && !name?('Transfer-Encoding')
          missing = defaults.reject { |name, _| name?(name) }

          missing.merge(value).map { |name, text| "#{name}: #{text}" }
        end

        private

        #: (String name) -> bool
        def name?(name) = value.keys.any? { |key| key.casecmp?(name) }

        # @override
        #: (untyped headers) -> Hash[String, String]
        def validate(headers)
          unless headers.is_a?(Hash)
            raise Soren::Error::ArgumentError, 'headers must be a Hash'
          end

          unless headers.all? { |name, text| name.is_a?(String) && text.is_a?(String) }
            raise Soren::Error::ArgumentError, 'header keys and values must be Strings'
          end

          unless headers.keys.all? { |name| name.valid_encoding? && name.match?(NAME) }
            raise Soren::Error::ArgumentError, 'header keys must be valid header names'
          end

          if headers.values.any? { |text| text.include?("\r") || text.include?("\n") }
            raise Soren::Error::ArgumentError, 'header values must not contain line breaks'
          end

          headers.dup
        end
      end
    end
  end
end
