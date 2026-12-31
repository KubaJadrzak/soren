# typed: strict
# frozen_string_literal: true

require_relative '../base'

module Soren
  module Types
    module Connection
      #: [Value = Integer]
      class Port < Base
        #: -> Integer
        def to_i = value

        private

        # @override
        #: (untyped port) -> Integer
        def validate(port)
          if port.is_a?(String)
            begin
              port = Integer(port)
            rescue ArgumentError
              raise Soren::Error::ArgumentError, 'port must be a valid integer or string convertible to integer'
            end
          end

          unless port.is_a?(Integer)
            raise Soren::Error::ArgumentError, 'port must be an integer'
          end

          unless port.between?(1, 65535)
            raise Soren::Error::ArgumentError, 'port must be between 1 and 65535'
          end

          port
        end
      end
    end
  end
end
