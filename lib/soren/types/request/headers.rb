# typed: strict
# frozen_string_literal: true

require_relative '../base'

module Soren
  module Types
    module Request
      #: [Value = Hash[String, String]]
      class Headers < Base
        #: (untyped headers, ?content_length: Integer?) -> void
        def initialize(headers, content_length: nil)
          @content_length = content_length #: Integer?
          super(headers)
        end

        #: -> Hash[String, String]
        def to_h = value

        #: (host: untyped) -> Array[String]
        def to_http(host:)
          unless host.is_a?(String) && !host.strip.empty?
            raise Soren::Error::ArgumentError, 'host must be a non-empty String'
          end

          request_headers = value.dup
          unless request_headers.keys.any? { |key| key.casecmp?('host') }
            request_headers['Host'] = host
          end

          request_headers.map { |key, value| "#{key}: #{value}" }
        end

        private

        # @override
        #: (untyped headers) -> Hash[String, String]
        def validate(headers)
          unless headers.is_a?(Hash)
            raise Soren::Error::ArgumentError, 'headers must be a Hash'
          end

          unless headers.all? { |key, value| key.is_a?(String) && value.is_a?(String) }
            raise Soren::Error::ArgumentError, 'header keys and values must be Strings'
          end

          if headers.flatten.any? { |text| text.include?("\r") || text.include?("\n") }
            raise Soren::Error::ArgumentError, 'header keys and values must not contain line breaks'
          end

          return headers if @content_length.nil? || headers.keys.any? { |key| key.casecmp?('content-length') }

          headers.merge('Content-Length' => @content_length.to_s)
        end
      end
    end
  end
end
