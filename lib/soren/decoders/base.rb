# typed: strict
# frozen_string_literal: true

require 'zlib'

module Soren
  module Decoders
    # @abstract
    class Base
      #: (String body) -> void
      def initialize(body)
        @body = body #: String
      end

      #: -> String
      def decode
        return @body if @body.empty?

        inflate
      rescue Zlib::Error
        raise Soren::Error::ParseError, "invalid #{encoding} encoded body"
      end

      private

      # @abstract
      #: -> String
      def encoding = super

      # @abstract
      #: -> String
      def inflate = super
    end
  end
end
