# typed: strict
# frozen_string_literal: true

require_relative '../../test_helper'
require 'socket'
require 'stringio'

module Soren
  module Socket
    class ReaderTest < Minitest::Test
      #: -> void
      def test_reads_lines_one_by_one
        reader = Reader.new(StringIO.new("first\r\nsecond\r\n"), deadline: Deadline.start(5.0))

        assert_equal "first\r\n", reader.read_line
        assert_equal "second\r\n", reader.read_line
        assert_nil reader.read_line
      end

      #: -> void
      def test_does_not_return_line_that_is_cut_off
        reader = Reader.new(StringIO.new("first\r\nlast"), deadline: Deadline.start(5.0))

        assert_equal "first\r\n", reader.read_line
        assert_nil reader.read_line
      end

      #: -> void
      def test_reads_line_that_arrives_in_parts
        reading, writing = UNIXSocket.pair
        Thread.new do
          writing.write('HTTP/1.1 ')
          sleep 0.05
          writing.write("200 OK\r\n")
        end
        reader = Reader.new(reading, deadline: Deadline.start(5.0))

        assert_equal "HTTP/1.1 200 OK\r\n", reader.read_line
      ensure
        reading&.close
        writing&.close
      end

      #: -> void
      def test_reads_exact_number_of_bytes_after_a_line
        reader = Reader.new(StringIO.new("line\r\nhelloTRAILING"), deadline: Deadline.start(5.0))

        assert_equal "line\r\n", reader.read_line
        assert_equal 'hello', reader.read_exactly(5)
        assert_equal 'TRAILING', reader.read_all
      end

      #: -> void
      def test_reads_more_than_one_chunk
        body = 'x' * ((Reader::CHUNK_SIZE * 2) + 1)

        assert_equal body, Reader.new(StringIO.new(body), deadline: Deadline.start(5.0)).read_exactly(body.bytesize)
        assert_equal body, Reader.new(StringIO.new(body), deadline: Deadline.start(5.0)).read_all
      end

      #: -> void
      def test_raises_when_source_ends_before_the_requested_length
        reader = Reader.new(StringIO.new('half'), deadline: Deadline.start(5.0))

        error = assert_raises(Soren::Error::ReadError) { reader.read_exactly(1 << 64) }

        assert_equal 'unexpected EOF while reading', error.message
      end

      #: -> void
      def test_raises_read_timeout_when_nothing_arrives
        reading, writing = UNIXSocket.pair
        reader = Reader.new(reading, deadline: Deadline.start(0.05))

        assert_raises(Soren::Error::ReadTimeout) { reader.read_line }
      ensure
        reading&.close
        writing&.close
      end

      #: -> void
      def test_raises_read_timeout_when_data_arrives_too_slowly
        reading, writing = UNIXSocket.pair
        writer = Thread.new do
          loop do
            writing.write('x')
            sleep 0.01
          end
        end
        reader = Reader.new(reading, deadline: Deadline.start(0.1))

        assert_raises(Soren::Error::ReadTimeout) { reader.read_line }
      ensure
        writer&.kill
        writer&.join
        reading&.close
        writing&.close
      end
    end
  end
end
