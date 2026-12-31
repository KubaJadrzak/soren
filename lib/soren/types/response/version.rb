# typed: strict
# frozen_string_literal: true

require_relative '../base'

module Soren
  module Types
    module Response
      #: [Value = String]
      class Version < Base
        private

        # @override
        #: (untyped version) -> String
        def validate(version)
          unless version.is_a?(String) && version.match?(%r{\AHTTP/\d+\.\d+\z})
            raise Soren::Error::ParseError, 'version must match HTTP/<major>.<minor>'
          end

          version
        end
      end
    end
  end
end
