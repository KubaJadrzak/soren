# typed: strict
# frozen_string_literal: true

require_relative 'base'
require_relative '../../../defaults/options'

module Soren
  module Types
    module Options
      module Timeout
        #: [Value = Float]
        class ConnectTimeout < Base
          private

          # @override
          #: -> Float
          def default = Soren::Defaults::Options::CONNECT_TIMEOUT
        end
      end
    end
  end
end
