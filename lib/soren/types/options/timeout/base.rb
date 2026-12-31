# typed: strict
# frozen_string_literal: true

require_relative '../../base'

module Soren
  module Types
    module Options
      module Timeout
        # @abstract
        #: [Value = Float]
        class Base < Types::Base
          #: -> Float
          def to_f = value

          private

          # @abstract
          #: -> Float
          def default = super

          # @override
          #: (untyped timeout) -> Float
          def validate(timeout)
            timeout = default if timeout.to_s.strip.empty?

            if timeout.is_a?(String)
              begin
                timeout = Float(timeout)
              rescue ArgumentError
                raise Soren::Error::ArgumentError, 'timeout must be a float'
              end
            end

            if timeout.is_a?(Integer)
              timeout = timeout.to_f
            end

            unless timeout.is_a?(Float)
              raise Soren::Error::ArgumentError, 'timeout must be a float'
            end

            if timeout.negative?
              raise Soren::Error::ArgumentError, 'timeout must be greater than or equal to 0'
            end

            timeout
          end
        end
      end
    end
  end
end
