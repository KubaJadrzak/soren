# typed: strict
# frozen_string_literal: true

require_relative '../test_helper'
require 'socket'
require 'stringio'
require_relative '../../lib/soren/deadline'

module Soren
  class DeadlineTest < Minitest::Test
    #: -> void
    def test_start_uses_monotonic_clock_and_second_timeout
      deadline = Process.stub(:clock_gettime, ->(*_) { 100.0 }) do
        Deadline.start(2.5)
      end

      assert_in_delta 1.5, Process.stub(:clock_gettime, ->(*_) { 101.0 }) { deadline.remaining }, 0.0001
    end

    #: -> void
    def test_remaining_returns_zero_when_deadline_passed
      deadline = Deadline.new(99.0)

      remaining = Process.stub(:clock_gettime, ->(*_) { 100.0 }) { deadline.remaining }

      assert_equal 0.0, remaining
    end

    #: -> void
    def test_expired_is_false_when_deadline_not_reached
      deadline = Deadline.new(100.1)

      expired = Process.stub(:clock_gettime, ->(*_) { 100.0 }) { deadline.expired? }

      assert_equal false, expired
    end

    #: -> void
    def test_expired_is_true_when_deadline_reached
      deadline = Deadline.new(100.0)

      expired = Process.stub(:clock_gettime, ->(*_) { 100.0 }) { deadline.expired? }

      assert_equal true, expired
    end

    #: -> void
    def test_await_returns_result_of_the_block
      deadline = Deadline.start(1.0)

      result = deadline.await(StringIO.new, Soren::Error::TimeoutError.new('too slow')) { 'done' }

      assert_equal 'done', result
    end

    #: -> void
    def test_await_repeats_the_block_until_the_socket_is_readable
      reading, writing = UNIXSocket.pair
      Thread.new do
        sleep 0.05
        writing.write('hello')
      end
      attempts = 0

      result = Deadline.start(5.0).await(reading, Soren::Error::TimeoutError.new('too slow')) do
        attempts += 1
        reading.read_nonblock(5, exception: false)
      end

      assert_equal 'hello', result
      assert_equal 2, attempts
    ensure
      reading&.close
      writing&.close
    end

    #: -> void
    def test_await_raises_given_error_when_deadline_passes
      reading, writing = UNIXSocket.pair

      error = assert_raises(Soren::Error::ReadTimeout) do
        Deadline.start(0.05).await(reading, Soren::Error::ReadTimeout.new('too slow')) { :wait_readable }
      end

      assert_equal 'too slow', error.message
    ensure
      reading&.close
      writing&.close
    end
  end
end
