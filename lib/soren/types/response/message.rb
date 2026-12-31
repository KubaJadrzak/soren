# typed: strict
# frozen_string_literal: true

require_relative '../base'

module Soren
  module Types
    module Response
      #: [Value = String]
      class Message < Base
        private

        # @override
        #: (untyped message) -> String
        def validate(message)
          unless message.is_a?(String)
            raise Soren::Error::ParseError, 'message must be a String'
          end

          message
        end
      end
    end
  end
end
