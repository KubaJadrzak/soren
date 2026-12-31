# typed: strict
# frozen_string_literal: true

require_relative '../base'

module Soren
  module Types
    module Request
      #: [Value = String?]
      class Body < Base
        #: -> String?
        def to_s = value

        #: -> String?
        def to_http = value

        private

        # @override
        #: (untyped body) -> String?
        def validate(body)
          return if body.nil?

          unless body.is_a?(String)
            raise Soren::Error::ArgumentError, 'body must be a String or nil'
          end

          body
        end
      end
    end
  end
end
