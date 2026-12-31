# typed: strict
# frozen_string_literal: true

require_relative '../base'

module Soren
  module Types
    module Connection
      #: [Value = String]
      class Scheme < Base
        #: -> bool
        def https?
          value == 'https'
        end

        #: -> Integer
        def default_port
          https? ? 443 : 80
        end

        private

        # @override
        #: (untyped scheme) -> String
        def validate(scheme)
          unless scheme.is_a?(String) && !scheme.strip.empty?
            raise Soren::Error::ArgumentError, 'scheme must be a non-empty String'
          end

          scheme_lower = scheme.downcase
          unless %w[http https].include?(scheme_lower)
            raise Soren::Error::ArgumentError, 'scheme must be either http or https'
          end

          scheme_lower
        end
      end
    end
  end
end
