# typed: strict
# frozen_string_literal: true

require_relative '../base'

module Soren
  module Types
    module Request
      #: [Value = String]
      class Method < Base
        ALLOWED_METHODS = %w[get post put patch delete].freeze
        METHODS_WITH_BODY = %w[post put patch].freeze

        #: -> String
        def to_http
          value.upcase
        end

        #: -> bool
        def expects_body?
          METHODS_WITH_BODY.include?(value)
        end

        private

        # @override
        #: (untyped method) -> String
        def validate(method)
          unless method.is_a?(String) || method.is_a?(Symbol)
            raise Soren::Error::ArgumentError, 'method must be a non-empty String or Symbol'
          end

          normalized_method = method.to_s.downcase

          if normalized_method.strip.empty?
            raise Soren::Error::ArgumentError, 'method must be a non-empty String or Symbol'
          end

          unless ALLOWED_METHODS.include?(normalized_method)
            raise Soren::Error::ArgumentError, 'method must be one of get, post, put, patch, delete'
          end

          normalized_method
        end
      end
    end
  end
end
