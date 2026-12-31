# typed: strict
# frozen_string_literal: true

module Soren
  module Types
    # @abstract
    #: [Value < Object]
    class Base
      #: (untyped value) -> void
      def initialize(value)
        @value = validate(value) #: Value
      end

      #: -> String
      def to_s = value.to_s

      private

      #: Value
      attr_reader :value

      # @abstract
      #: (untyped value) -> Value
      def validate(value) = super
    end
  end
end
