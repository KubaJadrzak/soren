# typed: strict
# frozen_string_literal: true

require_relative '../../../../test_helper'
require_relative '../../../../../lib/soren/types/options/timeout/connect_timeout'

module Soren
  module Types
    module Options
      module Timeout
        class ConnectTimeoutTest < Minitest::Test
          #: -> void
          def test_uses_default
            timeout = ConnectTimeout.new(nil)

            assert_equal Soren::Defaults::Options::CONNECT_TIMEOUT, timeout.to_f
          end
        end
      end
    end
  end
end
