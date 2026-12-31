# typed: strict
# frozen_string_literal: true

require_relative '../../../../test_helper'
require_relative '../../../../../lib/soren/types/options/timeout/read_timeout'

module Soren
  module Types
    module Options
      module Timeout
        class ReadTimeoutTest < Minitest::Test
          #: -> void
          def test_uses_default
            timeout = ReadTimeout.new(nil)

            assert_equal Soren::Defaults::Options::READ_TIMEOUT, timeout.to_f
          end

          #: -> void
          def test_accepts_explicit_value
            timeout = ReadTimeout.new('1.2')

            assert_equal 1.2, timeout.to_f
          end
        end
      end
    end
  end
end
