# typed: strict
# frozen_string_literal: true

require_relative '../base'

module Soren
  module Types
    module Response
      #: [Value = Hash[String, Array[String]]]
      class Headers < Base
        #: -> Hash[String, Array[String]]
        def to_h = value

        #: (String key) -> Array[String]
        def get_all(key)
          value[key.downcase] || []
        end

        #: -> Integer?
        def content_length
          values = get_all('content-length')
          return if values.empty?

          length, *others = split_header_values(values).uniq
          raise Soren::Error::ParseError, 'invalid Content-Length' unless others.empty? && length&.match?(/\A\d+\z/)

          length.to_i
        end

        #: -> bool
        def chunked?
          split_header_values(get_all('transfer-encoding')).include?('chunked')
        end

        #: -> Array[String]
        def content_encodings
          split_header_values(get_all('content-encoding')).reject { |encoding| encoding.empty? || encoding == 'identity' }
        end

        private

        # @override
        #: (untyped headers) -> Hash[String, Array[String]]
        def validate(headers)
          unless headers.is_a?(Hash)
            raise Soren::Error::ParseError, 'headers must be a Hash'
          end

          normalized_headers = {} #: Hash[String, Array[String]]
          headers.each do |key, value|
            unless key.is_a?(String) && value.is_a?(Array) && value.all?(String)
              raise Soren::Error::ParseError, 'headers must be a Hash[String, Array[String]]'
            end

            (normalized_headers[key.downcase] ||= []).concat(value)
          end

          normalized_headers
        end

        #: (Array[String] values) -> Array[String]
        def split_header_values(values)
          values.flat_map do |value|
            value.split(',').map { |v| v.strip.downcase }
          end
        end
      end
    end
  end
end
