# typed: strict
# frozen_string_literal: true

require_relative '../deadline'

module Soren
  module Socket
    class Reader
      CHUNK_SIZE = 16_384

      #: (untyped io, deadline: Deadline) -> void
      def initialize(io, deadline:)
        @io = io #: untyped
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
          chunk = read_chunk
          return if chunk.nil?

          @buffer << chunk
        end

        line, separator, @buffer = @buffer.partition(terminator)
        line << separator
      end

      #: (Integer length) -> String
      def read_exactly(length)
        while @buffer.bytesize < length
          chunk = read_chunk
          raise Soren::Error::ReadError, 'unexpected EOF while reading' if chunk.nil?

          @buffer << chunk
        end

        @buffer.slice!(0, length).to_s
      end

      #: -> String
      def read_all
        while (chunk = read_chunk)
          @buffer << chunk
        end

        @buffer.slice!(0..).to_s
      end

      private

      #: -> String?
      def read_chunk
        @deadline.await(@io, Soren::Error::ReadTimeout.new('read timeout')) do
          @io.read_nonblock(CHUNK_SIZE, exception: false)
        end
      end
    end
  end
end
