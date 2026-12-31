# typed: strict
# frozen_string_literal: true

require_relative '../base'

module Soren
  module Types
    module Response
      #: [Value = Integer]
      class Code < Base
        NO_CONTENT = 204
        NOT_MODIFIED = 304

        #: -> Integer
        def to_i = value

        #: -> bool
        def no_body?
          skip_parsing? || value == NO_CONTENT || value == NOT_MODIFIED
        end

        #: -> bool
        def skip_parsing?
          (100..199).cover?(value)
        end

        private

        # @override
        #: (untyped code) -> Integer
        def validate(code)
          unless code.is_a?(Integer) && code.between?(100, 999)
            raise Soren::Error::ParseError, 'code must be an Integer between 100 and 999'
          end

          code
        end
      end
    end
  end
end
