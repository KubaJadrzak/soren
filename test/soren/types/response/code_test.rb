# typed: strict
# frozen_string_literal: true

require_relative '../../../test_helper'
require_relative '../../../../lib/soren/types/response/code'

module Soren
  module Types
    module Response
      class CodeTest < Minitest::Test
        #: -> void
        def test_accepts_valid_code
          code = Code.new(200)

          assert_equal 200, code.to_i
        end

        #: -> void
        def test_no_body_is_true_for_two_zero_four
          assert_equal true, Code.new(204).no_body?
        end

        #: -> void
        def test_no_body_is_true_for_three_zero_four
          assert_equal true, Code.new(304).no_body?
        end

        #: -> void
        def test_no_body_is_true_for_one_xx
          assert_equal true, Code.new(100).no_body?
          assert_equal true, Code.new(199).no_body?
        end

        #: -> void
        def test_no_body_is_false_for_two_zero_zero
          assert_equal false, Code.new(200).no_body?
        end

        #: -> void
        def test_accepts_code_outside_the_standard_classes
          assert_equal 999, Code.new(999).to_i
        end

        #: -> void
        def test_rejects_out_of_range_code
          error = assert_raises(Soren::Error::ParseError) { Code.new(99) }

          assert_equal 'code must be an Integer between 100 and 999', error.message
        end

        #: -> void
        def test_rejects_code_with_four_digits
          error = assert_raises(Soren::Error::ParseError) { Code.new(1000) }

          assert_equal 'code must be an Integer between 100 and 999', error.message
        end

        #: -> void
        def test_rejects_code_that_is_not_an_integer
          error = assert_raises(Soren::Error::ParseError) { Code.new('200') }

          assert_equal 'code must be an Integer between 100 and 999', error.message
        end
      end
    end
  end
end
