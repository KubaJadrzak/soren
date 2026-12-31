# typed: strict
# frozen_string_literal: true

require 'uri'

require_relative '../base'

module Soren
  module Types
    module Connection
      #: [Value = URI::HTTP]
      class Uri < Base
        #: -> String?
        def host
          value.hostname
        end

        #: -> Integer?
        def port
          value.port
        end

        #: -> String?
        def scheme
          value.scheme
        end

        private

        # @override
        #: (untyped uri) -> URI::HTTP
        def validate(uri)
          unless uri.is_a?(URI::HTTP)
            raise Soren::Error::ArgumentError, 'uri must be a URI::HTTP or URI::HTTPS object'
          end

          if uri.host.to_s.empty? || uri.port.nil? || uri.scheme.to_s.empty?
            raise Soren::Error::ArgumentError, 'uri must include a host, port and scheme'
          end

          uri
        end
      end
    end
  end
end
