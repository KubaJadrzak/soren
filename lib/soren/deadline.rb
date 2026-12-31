# typed: strict
# frozen_string_literal: true

module Soren
  class Deadline
    # The system refuses to wait for a very long time, such as Float::INFINITY.
    LONGEST_WAIT = 3600.0

    class << self
      #: (Float timeout) -> Soren::Deadline
      def start(timeout)
        new(Process.clock_gettime(Process::CLOCK_MONOTONIC).to_f + timeout)
      end
    end

    #: (Float deadline_at) -> void
    def initialize(deadline_at)
      @deadline_at = deadline_at #: Float
    end

    #: -> Float
    def remaining
      (@deadline_at - Process.clock_gettime(Process::CLOCK_MONOTONIC)).clamp(0.0, LONGEST_WAIT)
    end

    #: -> bool
    def expired?
      remaining <= 0
    end

    #: (untyped socket, Soren::Error::TimeoutError timeout_error) { -> untyped } -> untyped
    def await(socket, timeout_error, &)
      until expired?
        result = yield
        case result
        when :wait_readable then socket.to_io.wait_readable(remaining)
        when :wait_writable then socket.to_io.wait_writable(remaining)
        else return result
        end
      end

      raise timeout_error
    end
  end
end
