# typed: strict
# frozen_string_literal: true

require_relative '../base'

module Soren
  module Types
    module Request
      #: [Value = String]
      class Target < Base
        #: -> String
        def to_http = value

        private

        # @override
        #: (untyped target) -> String
        def validate(target)
          unless target.is_a?(String) && target.valid_encoding? && !target.strip.empty?
            raise Soren::Error::ArgumentError, 'target must be a valid, non-empty String'
          end

          unless target.start_with?('/')
            raise Soren::Error::ArgumentError, 'target must start with /'
          end

          if target.match?(/[[:cntrl:] ]/)
            raise Soren::Error::ArgumentError, 'target must not contain spaces or control characters'
          end

          target
        end
      end
    end
  end
end
