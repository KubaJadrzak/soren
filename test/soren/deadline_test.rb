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
      started_at = { Process::CLOCK_MONOTONIC => 100.0 }
      checked_at = { Process::CLOCK_MONOTONIC => 101.0 }

      deadline = Process.stub(:clock_gettime, ->(clock) { started_at[clock] }) { Deadline.start(2.5) }
      remaining = Process.stub(:clock_gettime, ->(clock) { checked_at[clock] }) { deadline.remaining }

      assert_in_delta 1.5, remaining, 0.0001
    end

    #: -> void
    def test_remaining_returns_zero_when_deadline_passed
      deadline = Deadline.new(99.0)

      remaining = Process.stub(:clock_gettime, ->(*_) { 100.0 }) { deadline.remaining }

      assert_equal 0.0, remaining
    end

    #: -> void
    def test_remaining_is_limited_for_a_very_long_timeout
      deadline = Deadline.start(Float::INFINITY)

      assert_equal Deadline::LONGEST_WAIT, deadline.remaining
      assert_equal false, deadline.expired?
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
      attempts = 0

      result = Deadline.start(5.0).await(reading, Soren::Error::TimeoutError.new('too slow')) do
        attempts += 1
        text = reading.read_nonblock(5, exception: false)
        writing.write('hello') if attempts == 1
        text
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
      attempts = 0

      error = assert_raises(Soren::Error::ReadTimeout) do
        Deadline.start(0.05).await(reading, Soren::Error::ReadTimeout.new('too slow')) do
          attempts += 1
          :wait_readable
        end
      end

      assert_equal 'too slow', error.message
      assert_operator attempts, :<, 10
    ensure
      reading&.close
      writing&.close
    end

    #: -> void
    def test_await_waits_while_the_socket_is_not_writable
      reading, writing = UNIXSocket.pair
      writing.write_nonblock('x' * 100_000, exception: false) while writing.wait_writable(0)
      attempts = 0

      assert_raises(Soren::Error::WriteTimeout) do
        Deadline.start(0.05).await(writing, Soren::Error::WriteTimeout.new('too slow')) do
          attempts += 1
          :wait_writable
        end
      end

      assert_operator attempts, :<, 10
    ensure
      reading&.close
      writing&.close
    end
  end
end
