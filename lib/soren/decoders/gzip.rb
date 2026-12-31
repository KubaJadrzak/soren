# typed: strict
# frozen_string_literal: true

require_relative 'base'

module Soren
  module Decoders
    class Gzip < Base
      private

      # @override
      #: -> String
      def encoding = 'gzip'

      # @override
      #: -> String
      def inflate
        Zlib.gunzip(@body)
      end
    end
  end
end
