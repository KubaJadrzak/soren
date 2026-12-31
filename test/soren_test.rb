# typed: strict
# frozen_string_literal: true

require_relative 'test_helper'

class SorenTest < Minitest::Test
  #: -> void
  def test_that_it_has_a_version_number
    refute_nil ::Soren::VERSION
  end
end
