# require 'onc_certification_g10_test_kit'
require_relative 'demo_endpoint'
require_relative 'groups/demo_group'

module DemoIG_STU1 # rubocop:disable Naming/ClassAndModuleCamelCase
  class DemoSuite < Inferno::TestSuite
    title 'Demonstration Suite'
    id 'demo'
    short_description 'Development suite for testing standard inputs and results'
    source_code_url 'https://github.com/inferno-framework/inferno-core'
    report_issue_url 'https://github.com/inferno-framework/inferno-core/issues'
    download_url 'https://github.com/inferno-framework/inferno-core/releases'
    ig_url 'http://example.com'

    # Ideas:
    # * Suite metadata (name, associated ig, version, etc etc)
    # * Be able to define new sequences that map inputs, force certain parameters, etc
    # * Allow suites / groups to have inputs (for suites inputs, have it be like what 'url'
    #   is for legacy inferno)
    # * Different types of gruops
    # * Default group?
    # * Sequences in groups should be uniquely identified, basically what inferno 'test cases'
    #   are.  Group id + sequence id.

    # group title: 'the first group',
    #   id: :first_group,
    #   link: 'http://example.com',
    #   description: %( This is the description for the first test! ) do

    # This is a little too simplistic, because we want groups to be able to
    # restrict params, map params, etc

    check_configuration do
      [
        {
          type: 'info',
          message: 'This suite has a configuration info message'
        },
        {
          type: 'warning',
          message: 'This suite has a configuration warning message'
        }
      ]
    end

    fhir_resource_validator do
      exclude_message { |message| message.type == 'info' }
    end

    config options: {
      wait_test_url: "#{Inferno::Application['base_url']}/custom/demo/resume",
      wait_test_fail_url: "#{Inferno::Application['base_url']}/custom/demo/resume_fail",
      wait_test_skip_url: "#{Inferno::Application['base_url']}/custom/demo/resume_skip",
      wait_test_omit_url: "#{Inferno::Application['base_url']}/custom/demo/resume_omit",
      wait_test_cancel_url: "#{Inferno::Application['base_url']}/custom/demo/resume_cancel",
      wait_expire_demo_url: "#{Inferno::Application['base_url']}/custom/demo/resume_expire_demo",
      attest_true_url: "#{Inferno::Application['base_url']}/custom/demo/resume_attest",
      attest_false_url: "#{Inferno::Application['base_url']}/custom/demo/resume_attest_fail"
    }

    group do
      id :simple_group
      title 'Group 1'
      group from: 'DemoIG_STU1::DemoGroup', title: 'Demo Group Instance 1'
    end

    # Note that in order to support test procedures that run the same group
    # under different conditions, groups in groups need to be considered
    # separate groups (so their results don't collide)
    group do
      id :repetitive_group

      input_order :bearer_token, :patient_id, :url

      title 'Group 2'
      group from: 'DemoIG_STU1::DemoGroup', id: 'DEF', title: 'Demo Group Instance 2'
      group from: 'DemoIG_STU1::DemoGroup' do
        id 'GHI'
        title 'Optional Demo Group Instance 3'
        optional
      end
    end

    group do
      id 'locked_group'
      title 'Locked Inputs Group'
      optional

      test 'Locked, required, empty input test' do
        input :locked_required_empty, title: 'Locked and Required (should not be runnable)',
                                      description: 'Example of locked, empty, required field',
                                      locked: true
        run { pass }
      end

      test 'Locked, required, filled input test' do
        input :locked_required_filled, title: 'Locked and Required (should be runnable)',
                                       description: 'Example of locked, filled, required field',
                                       default: 'example text',
                                       locked: true
        run { pass }
      end

      test 'Locked, optional, empty input test' do
        input :locked_optional_empty, title: 'Locked and Optional (should be runnable)',
                                      description: 'Example of locked, empty, optional field',
                                      locked: true,
                                      optional: true
        run { pass }
      end

      test 'Locked, optional, filled input test' do
        input :locked_optional_filled, title: 'Locked and Optional (should be runnable)',
                                       description: 'Example of locked, filled, optional field',
                                       default: 'example text',
                                       locked: true,
                                       optional: true
        run { pass }
      end
    end

    group do
      id 'hidden_group'
      title 'Hidden Inputs Group'
      description 'This group contains inputs that are either optional or locked and hidden from the UI.'

      optional

      test 'Hidden, optional, empty input test' do
        input :hidden_optional_empty, title: 'Hidden and Optional (should be runnable)',
                                      description: 'Example of hidden, empty, optional field',
                                      hidden: true,
                                      optional: true
        run { assert hidden_optional_empty.nil? }
      end

      test 'Hidden, optional, filled input test' do
        input :hidden_optional_filled, title: 'Hidden and Optional (should be runnable)',
                                       description: 'Example of hidden, filled, optional field',
                                       default: 'example text',
                                       hidden: true,
                                       optional: true
        run { assert hidden_optional_filled == 'example text' }
      end

      test 'Hidden, locked, filled input test' do
        input :hidden_locked_filled, title: 'Hidden and Locked (should be runnable)',
                                     description: 'Example of hidden, filled, locked field',
                                     default: 'example text',
                                     hidden: true,
                                     locked: true
        run { assert hidden_locked_filled == 'example text' }
      end

      test 'Hidden optional fields in AuthInfo input test' do
        input :auth_info_credentials,
              type: :auth_info, title: 'AuthInfo Credentials',
              description: 'Access mode AuthInfo input with `issue_time` and `expires_in` fields hidden',
              options: {
                mode: 'access',
                components: [
                  { name: :issue_time, optional: true, hidden: true },
                  { name: :expires_in, optional: true, hidden: true }
                ]
              },
              default: AuthInfoConstants
                .public_access_default
                .merge({ issue_time: '2025-03-13T14:15:50-04:00' }).to_json
        run do
          auth_info = AuthInfoConstants.public_access_default.merge({ issue_time: '2025-03-13T14:15:50-04:00' })
          auth_info.each do |key, original_value|
            received_value = auth_info_credentials.send(key)
            assert received_value == original_value,
                   "Expected fhir_client auth info `#{key}` to equal `#{original_value}`, " \
                   "but received `#{received_value}`"
          end
        end
      end

      test 'Hidden locked field in AuthInfo input test' do
        input :auth_mode_credentials,
              type: :auth_info, title: 'Auth Mode AuthInfo Credentials',
              description: 'Auth mode AuthInfo input with `pkce_support` field hidden',
              options: {
                mode: 'auth',
                components: [
                  { name: :pkce_support, locked: true, hidden: true }
                ]
              },
              default: AuthInfoConstants.public_default.to_json
        run do
          AuthInfoConstants.public_default.each do |key, original_value|
            received_value = auth_mode_credentials.send(key)
            assert received_value == original_value,
                   "Expected fhir_client auth info `#{key}` to equal `#{original_value}`, " \
                   "but received `#{received_value}`"
          end
        end
      end
    end

    group do
      id 'wait_group'
      title 'Wait Group'

      resume_test_route :get, '/resume' do |request|
        request.query_parameters['xyz']
      end

      resume_test_route :get, '/resume_fail', result: 'fail' do |request|
        request.query_parameters['xyz']
      end

      resume_test_route :get, '/resume_skip', result: 'skip' do |request|
        request.query_parameters['xyz']
      end

      resume_test_route :get, '/resume_omit', result: 'omit' do |request|
        request.query_parameters['xyz']
      end

      resume_test_route :get, '/resume_cancel', result: 'cancel' do |request|
        request.query_parameters['xyz']
      end

      test do
        title 'Pass test'
        run { pass }
      end

      test do
        title 'Wait test'
        receives_request :resume

        output :wait_test_url
        output :wait_test_fail_url
        output :wait_test_skip_url
        output :wait_test_omit_url
        output :wait_test_cancel_url

        run do
          identifier = 'abc'
          url_suffix = "?xyz=#{identifier}"
          wait_test_url = "#{config.options[:wait_test_url]}#{url_suffix}"
          wait_test_fail_url = "#{config.options[:wait_test_fail_url]}#{url_suffix}&message=User%20clicked%20fail"
          wait_test_skip_url = "#{config.options[:wait_test_skip_url]}#{url_suffix}"
          wait_test_omit_url = "#{config.options[:wait_test_omit_url]}#{url_suffix}"
          wait_test_cancel_url = "#{config.options[:wait_test_cancel_url]}#{url_suffix}"

          output(wait_test_url:)
          output(wait_test_fail_url:)
          output(wait_test_skip_url:)
          output(wait_test_omit_url:)
          output(wait_test_cancel_url:)

          wait(
            identifier:,
            message: %(
              [Follow this link to pass the test and proceed](#{wait_test_url}).

              [Follow this link to fail the test and proceed](#{wait_test_fail_url}).

              [Follow this link to skip the test and proceed](#{wait_test_skip_url}).

              [Follow this link to omit the test and proceed](#{wait_test_omit_url}).

              [Follow this link to cancel the test and proceed](#{wait_test_cancel_url}).

              Waiting to receive a request at one of:

              ```#{wait_test_url}```,

              ```#{wait_test_fail_url}```,

              ```#{wait_test_skip_url}```,

              ```#{wait_test_omit_url}```,

              ```#{wait_test_cancel_url}```.
            )
          )
        end
      end

      test do
        title 'Pass test'
        uses_request :resume
        run { pass }
      end
    end

    group do
      id 'easily_cancelled_test'
      title 'Tests that should be easily cancelled'

      test do
        title 'Pass Test'
        run { pass }
      end

      test do
        title 'Pausing test'
        input :cancel_pause_time, default: '30'

        run { sleep(cancel_pause_time.to_i) }
      end

      test do
        title 'Test after pause that would pass'

        run { pass }
      end
    end

    group do
      id 'run_as_group_examples'
      title 'Run as Group Examples'

      group do
        id 'run_as_group_multi'
        title 'Run as Group On (nested groups)'
        run_as_group

        group do
          id 'run_as_group_on'
          title 'Run as group also set at this level (should not be runnable)'
          run_as_group

          test do
            title 'Test should not be runnable'
            run { pass }
          end

          test do
            title 'Test should not be runnable'
            run { pass }
          end
        end

        group do
          id 'run_as_group_off'
          title 'Run as group not set at this level (should not be runnable)'

          test do
            title 'Test should not be runnable'
            run { pass }
          end

          test do
            title 'Test should not be runnable'
            run { pass }
          end
        end
      end

      group do
        id 'run_as_group_single'
        title 'Run as Group On (no nested groups)'
        run_as_group

        test do
          title 'Test should not be runnable'
          run { pass }
        end

        test do
          title 'Test should not be runnable'
          run { pass }
        end
      end
    end

    group do
      title 'missing_inputs group'
      description %(
        This group demonstrates a bug with missing inputs. If the bug is fixed,
        you should be able to run this group with no problems. If the bug is
        present, you will get a 422 when attempting to run this group.
      )
      input :url1

      test do
        title 'TEST 1'
        output :url2

        run do
          output url2: 'abc'
        end
      end

      test do
        title 'TEST 2'
        input :url1, name: :url2

        run do
          info url1
          pass
        end
      end
    end

    group do
      title 'Custom Suite Endpoints'
      description %(
        This group demonstrates custom suite endpoint functionality.
      )

      input :custom_bearer_token,
            description: 'This bearer token will be used to identify the incoming request'

      suite_endpoint :post, '/suite_endpoint', DemoEndpoint

      test do
        title 'Wait for request to suite endpoint'
        flag_as_tester_initiated_exchange

        run do
          wait(
            identifier: custom_bearer_token,
            message: "Waiting for a POST with bearer token: `#{custom_bearer_token}` to " \
                     "`#{Inferno::Application['base_url']}/custom/demo/suite_endpoint`"
          )
        end
      end

      test do
        title 'Named request from suite endpoint'
        uses_request :custom_request

        run do
          assert request.present?, 'Named request not found'
        end
      end

      test do
        title 'Tagged request from suite endpoint'

        run do
          load_tagged_requests('abc', 'def')
          assert request.present?, 'Tagged request not found'
        end
      end
    end

    group do
      id 'uncaught_exception_group'
      title 'Uncaught Exception Group'
      description 'This group contains a test that raises an uncaught exception, producing an error result.'

      test do
        title 'Raises an uncaught exception'
        run { raise 'This is an intentional uncaught exception for testing error handling' }
      end
    end

    group do
      title 'Assertions Group'
      description %(
        This group demonstrates some common assertsion.
      )

      group do
        title 'parsed_json_if_valid'

        test do
          title 'Pass on valid json'

          run do
            parsed = parsed_json_if_valid('{ "valid": "json" }')
            assert parsed.present?, 'not an error'
          end
        end

        test do
          title 'Log an error on invalid json, but continue'

          run do
            parsed = parsed_json_if_valid('NOT JSON')
            assert parsed.present?,
                   'This will appear because parsed json did not get returned - it was invalid but the test continued'
          end
        end

        test do
          title 'Fail on invalid json and end the test'

          run do
            parsed = parsed_json_if_valid('NOT JSON', continue: false)
            assert parsed.present?, 'This error will not show up because continue was set to false'
          end
        end
      end

      group do
        title 'assert_no_error_messages'

        test do
          title 'Pass because no error messages'

          run do
            add_message('warning', 'this is not an error.')
            assert_no_error_messages('See error messages.')
          end
        end

        test do
          title 'Fail because error messages'

          run do
            add_message('warning', 'this is not an error.')
            add_message('error', 'but this is an error.')
            assert_no_error_messages('See error messages.')
          end
        end

        test do
          title 'Do not skip because no error messages'

          run do
            add_message('warning', 'this is not an error.')
            skip_if error_messages?, 'See error messages.'
          end
        end

        test do
          title 'skip because error messages'

          run do
            add_message('warning', 'this is not an error.')
            add_message('error', 'but this is an error.')
            add_message('warning', 'this is not an error.')
            skip_if error_messages?, 'See error messages.'
          end
        end
      end
    end

    group do
      id 'attestation_group'
      title 'Attestation Group'
      description %(
        This group demonstrates attestation-style tests where a user manually
        attests to a behavior that Inferno cannot independently verify.
      )

      resume_test_route :get, '/resume_attest' do |request|
        request.query_parameters['xyz']
      end

      resume_test_route :get, '/resume_attest_fail', result: 'fail' do |request|
        request.query_parameters['xyz']
      end

      test do
        title 'Attest to system behavior'
        description %(
          Since Inferno cannot independently verify this behavior, this test provides
          testers with an opportunity to attest to whether their system supports it.
        )
        flag_as_attestation

        output :attest_true_url
        output :attest_false_url

        run do
          identifier = 'attest_demo'
          url_suffix = "?xyz=#{identifier}"
          attest_true_url = "#{config.options[:attest_true_url]}#{url_suffix}"
          attest_false_url = "#{config.options[:attest_false_url]}#{url_suffix}"

          output(attest_true_url:)
          output(attest_false_url:)

          wait(
            identifier:,
            message: %(
              **Attestation**:

              I attest that the system supports a behavior that Inferno cannot
              independently verify.

              [Click here](#{attest_true_url}) if the above statement is **true**.

              [Click here](#{attest_false_url}) if the above statement is **false**.
            )
          )
        end
      end

      test do
        title 'Visually inspect system behavior'
        description %(
          Since Inferno cannot independently verify this behavior, this test asks
          testers to visually inspect the system and report whether it behaves as expected.
        )
        flag_as_visual_inspection

        run do
          identifier = 'visual_inspection_demo'
          url_suffix = "?xyz=#{identifier}"
          inspect_true_url = "#{config.options[:attest_true_url]}#{url_suffix}"
          inspect_false_url = "#{config.options[:attest_false_url]}#{url_suffix}"

          wait(
            identifier:,
            message: %(
              **Visual Inspection**:

              Inspect the system and confirm that it displays the expected behavior.

              [Click here](#{inspect_true_url}) if the system behaves as expected.

              [Click here](#{inspect_false_url}) if the system does **not** behave as expected.
            )
          )
        end
      end
    end

    group do
      id 'message_normalization_sort_group'
      title 'Execute Script Message Normalization Sort Group'
      description %(
        This group demonstrates that messages are sorted based on their normalized
        content when comparing runs within a script execution.
      )

      test do
        title 'Messages where normalized sort order differs from raw sort order'
        input :normalization_sort_url,
              title: 'Normalization Sort URL',
              description: 'A URL included in messages. Use http://aaa.example.com for ' \
                           'expected results and http://zzz.example.com for the comparison ' \
                           'run to exercise normalization-based sort ordering.',
              default: 'http://aaa.example.com'

        run do
          add_message('info', "#{normalization_sort_url}: response received")
          add_message('info', 'http://middle.example.com: fixed message')
          pass
        end
      end
    end

    group do
      id 'conditional_group'
      title 'Conditional Inputs Group'
      optional

      def list_options
        [
          { value: 'copy_paste', label: 'Paste JSON' },
          { value: 'url', label: 'URL to FHIR Bundle' },
          { value: 'summary_op', label: '$summary Operation' }
        ]
      end

      def checkbox_options
        list_options.map { |option| { value: option[:value].to_s, label: option[:label] } }
      end

      def checkbox_default
        checkbox_options[0][:value]
      end

      test 'Conditional, optional, empty input test (Radio)' do
        input :get_type_radio, title: 'How to get Bundle (Radio)', type: 'radio', options: {
          list_options: list_options
        }
        input :bundle_copy_paste_radio, title: 'Paste JSON (Radio)', type: 'textarea', optional: true,
                                        enable_when: { input_name: 'get_type_radio', value: 'copy_paste' }
        input :bundle_url_radio, title: 'URL to FHIR Bundle (Radio)', type: 'text', optional: true,
                                 enable_when: { input_name: 'get_type_radio', value: 'url' }
        input :fhir_server_url_radio, title: 'FHIR Server URL (Radio)', type: 'text', optional: true,
                                      enable_when: { input_name: 'get_type_radio', value: 'summary_op' }
        input :patient_identifier_radio, title: 'Patient ID (Radio)', type: 'text', optional: true,
                                         enable_when: { input_name: 'get_type_radio', value: 'summary_op' }

        run { pass }
      end

      test 'Conditional, optional, empty input test (Select)' do
        input :get_type_select, title: 'How to get Bundle (Select)', type: 'select', default: 'copy_paste', options: {
          list_options: list_options
        }
        input :bundle_copy_paste_select, title: 'Paste JSON (Select)', type: 'textarea', optional: true,
                                         enable_when: { input_name: 'get_type_select', value: 'copy_paste' }
        input :bundle_url_select, title: 'URL to FHIR Bundle (Select)', type: 'text', optional: true,
                                  enable_when: { input_name: 'get_type_select', value: 'url' }
        input :fhir_server_url_select, title: 'FHIR Server URL (Select)', type: 'text', optional: true,
                                       enable_when: { input_name: 'get_type_select', value: 'summary_op' }
        input :patient_identifier_select, title: 'Patient ID (Select)', type: 'text', optional: true,
                                          enable_when: { input_name: 'get_type_select', value: 'summary_op' }
        run { pass }
      end

      test 'Conditional, required, empty input test (Checkbox)' do
        title 'Conditional, optional, empty input test (Checkbox)'
        description %(
          Demonstrates enable_when for a checkbox input, whose value is a
          JSON-encoded array. Select 'URL to FHIR Bundle' and '$summary
          Operation' (in either order) to trigger the dependent field below.
          Note that list_options defines 'url' before 'summary_op', so the
          submitted value is serialized as '["url","summary_op"]' regardless
          of click order, while enable_when.value here is written in the
          documented sorted-array form '["summary_op","url"]'. The dependent
          field only appears if these are compared as normalized/sorted sets
          rather than as raw strings. Also the dependent field is only
          required if it is enabled.
        )
        input :get_type_checkbox, title: 'How to get Bundle (Checkbox)', type: 'checkbox', default: [checkbox_default],
                                  options: {
                                    list_options: checkbox_options
                                  }
        input :bundle_url_and_summary_checkbox, title: 'Shown when URL + $summary are both selected (Checkbox)',
                                                type: 'text', optional: false,
                                                enable_when: { input_name: 'get_type_checkbox',
                                                               value: '["summary_op","url"]' }

        run { pass }
      end

      test do
        title 'Conditional input chain'
        description %(
          Demonstrate that when one conditional input is dependent on another
          conditional input, the first cannot be enabled when the input it
          is dependent on is disabled.
        )

        input :make_requests,
              title: 'Get data?',
              description: %(
                Whether to fetch data or not
              ),
              type: 'radio',
              default: 'true',
              options: {
                list_options: [
                  { label: 'Yes', value: 'true' },
                  { label: 'No', value: 'false' }
                ]
              }
        input :get_type_radio_sub, title: 'How to get Bundle', type: 'radio', default: 'copy_paste', options: {
          list_options: list_options
        }, enable_when: { input_name: 'make_requests', value: 'true' }
        input :bundle_copy_paste_radio_sub, title: 'Paste JSON (Select)', type: 'textarea', optional: false,
                                            enable_when: { input_name: 'get_type_radio_sub', value: 'copy_paste' }
        input :bundle_url_radio_sub, title: 'URL to FHIR Bundle (Select)', type: 'text', optional: false,
                                     enable_when: { input_name: 'get_type_radio_sub', value: 'url' }
        input :fhir_server_url_radio_sub, title: 'FHIR Server URL (Select)', type: 'text', optional: false,
                                          enable_when: { input_name: 'get_type_radio_sub', value: 'summary_op' }
        input :patient_identifier_radio_sub, title: 'Patient ID (Select)', type: 'text', optional: false,
                                             enable_when: { input_name: 'get_type_radio_sub', value: 'summary_op' }

        run { pass }
      end

      # Test with circular enable_when dependencies, which causes boot-time errors
      # and prevents Inferno from starting. Un-comment to verify that behavior
      # test do
      #   title 'enable_when input cycle test'
      #   id 'enable_when_input_cycle_test'
      #   input :a,
      #         title: 'A',
      #         enable_when: { input_name: 'b', value: 'anything' }
      #   input :b,
      #         title: 'B',
      #         enable_when: { input_name: 'a', value: 'anything' }
      #   input :c,
      #         title: 'C',
      #         enable_when: { input_name: 'c', value: 'anything' }

      #   run { pass }
      # end

      # Test with an enable_when dependency that points to a non-existent input, which
      # causes boot-time errors and prevents Inferno from starting. Un-comment to verify
      # that behavior
      # test do
      #   title 'enable_when undefined reference test'
      #   id 'enable_when_undefined_reference_test'
      #   input :a,
      #         title: 'A',
      #         enable_when: { input_name: 'b', value: 'anything' }
      #   run { pass }
      # end
    end

    group do
      id 'wait_cancel_group'
      title 'Wait Cancellation Group'
      optional

      resume_test_route :get, '/resume_expire_demo' do |request|
        request.query_parameters['xyz']
      end

      test do
        title 'Wait timeout expiry demo'
        receives_request :resume_expire_demo

        run do
          identifier = 'expire_demo'

          wait(
            identifier:,
            timeout: 3,
            message: %(
              This test is to show off the wait UI when time expires.
              Watch the countdown below reach zero, then click CANCEL to finish the test.
            )
          )
        end
      end
    end
  end
end
