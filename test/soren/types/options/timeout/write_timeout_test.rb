# typed: strict
# frozen_string_literal: true

require_relative '../../../../test_helper'
require_relative '../../../../../lib/soren/types/options/timeout/write_timeout'

module Soren
  module Types
    module Options
      module Timeout
        class WriteTimeoutTest < Minitest::Test
          #: -> void
          def test_uses_default
            timeout = WriteTimeout.new(nil)

            assert_equal Soren::Defaults::Options::WRITE_TIMEOUT, timeout.to_f
          end
        end
      end
    end
  end
end
