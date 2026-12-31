# typed: strict
# frozen_string_literal: true

require 'stringio'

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
        Zlib::GzipReader.new(StringIO.new(@body)).read
      end
    end
  end
end
