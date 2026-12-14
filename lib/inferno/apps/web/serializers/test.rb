require_relative 'hash_value_extractor'
require_relative 'input'
require_relative 'requirements_filtering_extractor'

module Inferno
  module Web
    module Serializers
      class Test < Serializer
        identifier :id

        field :short_id
        field :title
        field :short_title
        field :inputs do |test, options|
          suite_options = options[:suite_options]
          Input.render_as_hash(test.available_inputs(suite_options).values)
        end
        field :output_definitions, name: :outputs, extractor: HashValueExtractor
        field :description
        field :short_description
        field :input_instructions
        field :user_runnable?, name: :user_runnable
        field :optional?, name: :optional
        field :simulation_verification?, name: :is_simulation_verification
        field :attestation?, name: :is_attestation
        field :visual_inspection?, name: :is_visual_inspection
        field :tester_initiated_exchange?, name: :is_tester_initiated_exchange
        field :verifies_requirements, if: :field_present?, extractor: RequirementsFilteringExtractor
      end
    end
  end
end
