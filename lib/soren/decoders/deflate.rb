# typed: strict
# frozen_string_literal: true

require_relative 'base'

module Soren
  module Decoders
    class Deflate < Base
      private

      # @override
      #: -> String
      def encoding = 'deflate'

      # @override
      #: -> String
      def inflate
        Zlib::Inflate.inflate(@body)
      rescue Zlib::Error
        inflate_raw
      end

      #: -> String
      def inflate_raw
        inflater = Zlib::Inflate.new(-Zlib::MAX_WBITS)
        inflater << @body
        inflater.finish
      ensure
        inflater&.close
      end
    end
  end
end
