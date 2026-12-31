# typed: strict
# frozen_string_literal: true

require_relative '../base'

module Soren
  module Types
    module Response
      #: [Value = String]
      class Body < Base
        private

        # @override
        #: (untyped body) -> String
        def validate(body)
          unless body.is_a?(String)
            raise Soren::Error::ParseError, 'body must be a String'
          end

          body
        end
      end
    end
  end
end
