# typed: strict
# frozen_string_literal: true

require 'stringio'

require_relative '../deadline'
require_relative '../defaults/options'

module Soren
  module Socket
    class Reader
      CHUNK_SIZE = 16_384

      #: (untyped source, ?deadline: Deadline) -> void
      def initialize(source, deadline: Deadline.start(Soren::Defaults::Options::READ_TIMEOUT))
        @io = to_io(source) #: untyped
        @deadline = deadline #: Deadline
        @buffer = String.new #: String
      end

      #: -> String?
      def read_line
        read_line_with_terminator("\n")
      end

      #: (String terminator) -> String?
      def read_line_with_terminator(terminator)
        until @buffer.include?(terminator)
          chunk = read_chunk(CHUNK_SIZE)
          break if chunk.nil?

          @buffer << chunk
        end

        line, separator, @buffer = @buffer.partition(terminator)
        line << separator
        line unless line.empty?
      end

      #: (Integer length) -> String
      def read_exactly(length)
        data = +''

        while data.bytesize < length
          missing = length - data.bytesize
          chunk = @buffer.empty? ? read_chunk(missing) : @buffer.slice!(0, missing)
          raise Soren::Error::ReadError, 'unexpected EOF while reading' if chunk.nil?

          data << chunk
        end

        data
      end

      #: -> String
      def read_all
        while (chunk = read_chunk(CHUNK_SIZE))
          @buffer << chunk
        end

        @buffer.slice!(0..).to_s
      end

      private

      #: (Integer limit) -> String?
      def read_chunk(limit)
        @deadline.await(@io, Soren::Error::ReadTimeout.new('read timeout')) do
          @io.read_nonblock([limit, CHUNK_SIZE].min, exception: false)
        end
      end

      #: (untyped source) -> untyped
      def to_io(source)
        return source if source.respond_to?(:read_nonblock)

        if source.is_a?(String)
          return StringIO.new(source)
        end

        raise Soren::Error::ParseError, 'source must be a readable IO object or String'
      end
    end
  end
end
