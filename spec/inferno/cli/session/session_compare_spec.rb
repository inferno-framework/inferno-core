require 'cgi'
require_relative '../../../../lib/inferno/apps/cli/session/session_compare'

RSpec.describe Inferno::CLI::Session::SessionCompare do
  let(:actual_results) do
    File.read(File.join(__dir__, '..', '..', '..', 'fixtures', 'simple_session_results.json'))
  end
  let(:actual_results_parsed) { JSON.parse(actual_results) }
  let(:actual_results_session_id) { actual_results_parsed.first['test_session_id'] }
  let(:actual_results_run_id) { actual_results_parsed.first['test_run_id'] }
  let(:expected_results_session_id) { 'AAAAAAAAA' }
  let(:expected_results_run_id) { '0017d9cc-8c56-41e7-a9b3-529b68e0b526' }
  let(:expected_results) do
    actual_results
      .gsub(actual_results_session_id, expected_results_session_id)
      .gsub(actual_results_run_id, expected_results_run_id)
  end
  let(:expected_results_parsed) { JSON.parse(expected_results) }
  let(:inferno_host) { 'https://inferno.healthit.gov/suites' }
  let(:session_details_body) do
    {
      id: actual_results_session_id,
      test_suite_id: 'demo',
      test_suite: {
        id: 'demo',
        short_id: '1',
        test_groups: [
          {
            id: 'demo-wait_group',
            short_id: '1.1',
            tests: [
              { id: 'demo-wait_group-Test01', short_id: '1.1.01' },
              { id: 'demo-wait_group-Test02', short_id: '1.1.02' },
              { id: 'demo-wait_group-Test03', short_id: '1.1.03' }
            ]
          }
        ],
        tests: []
      }
    }.to_json
  end

  before do
    stub_request(:get, "#{inferno_host}/api/test_sessions/#{actual_results_session_id}")
      .to_return(status: 200, body: session_details_body)
  end

  describe 'when comparing results only' do
    it 'passes when results are equivalent' do
      actual_results_request =
        stub_request(
          :get,
          "#{inferno_host}/api/test_sessions/#{actual_results_session_id}/results"
        ).to_return(status: 200, body: actual_results)
      expected_results_request =
        stub_request(
          :get,
          "#{inferno_host}/api/test_sessions/#{expected_results_session_id}/results"
        ).to_return(status: 200, body: expected_results)

      options = { inferno_base_url: inferno_host, expected_results_session: expected_results_session_id }
      expect do
        expect { described_class.new(actual_results_session_id, options).run }
          .to raise_error(an_instance_of(SystemExit).and(having_attributes(status: 0)))
      end.to output(/.+/).to_stdout
      expect(actual_results_request).to have_been_made.once
      expect(expected_results_request).to have_been_made.once
    end

    it 'fails when results are different' do
      actual_results_parsed.last['result'] = 'fail'
      actual_results_request =
        stub_request(
          :get,
          "#{inferno_host}/api/test_sessions/#{actual_results_session_id}/results"
        ).to_return(status: 200, body: actual_results_parsed.to_json)
      expected_results_request =
        stub_request(
          :get,
          "#{inferno_host}/api/test_sessions/#{expected_results_session_id}/results"
        ).to_return(status: 200, body: expected_results)

      options = { inferno_base_url: inferno_host, expected_results_session: expected_results_session_id }
      expect do
        expect { described_class.new(actual_results_session_id, options).run }
          .to raise_error(an_instance_of(SystemExit).and(having_attributes(status: 3)))
      end.to output(/.+/).to_stdout
      expect(actual_results_request).to have_been_made.once
      expect(expected_results_request).to have_been_made.once
    end
  end

  describe 'when comparing messages' do
    let(:result_with_messages) do
      {
        messages: [
          {
            message: 'Patient/85: Patient.extension[0].extension[0].value.ofType(Coding): something is wrong',
            type: 'info'
          },
          {
            message: 'Patient/85: Patient.extension[1].extension[0].value.ofType(Coding): also wrong',
            type: 'info'
          },
          {
            message: 'Patient/85: Patient.identifier[2].type: and also wrong',
            type: 'warning'
          }
        ],
        result: 'pass',
        test_id: 'us_core_v610-us_core_v610_fhir_api-us_core_v610_patient-us_core_v610_patient_validation_test'
      }
    end

    it 'passes when no messages' do
      result_with_messages[:messages] = []
      actual_results_request =
        stub_request(
          :get,
          "#{inferno_host}/api/test_sessions/#{actual_results_session_id}/results"
        ).to_return(status: 200, body: [result_with_messages].to_json)
      expected_results_request =
        stub_request(
          :get,
          "#{inferno_host}/api/test_sessions/#{expected_results_session_id}/results"
        ).to_return(status: 200, body: [result_with_messages].to_json)

      options = { inferno_base_url: inferno_host, expected_results_session: expected_results_session_id,
                  compare_messages: true }
      expect do
        expect { described_class.new(actual_results_session_id, options).run }
          .to raise_error(an_instance_of(SystemExit).and(having_attributes(status: 0)))
      end.to output(/.+/).to_stdout
      expect(actual_results_request).to have_been_made.once
      expect(expected_results_request).to have_been_made.once
    end

    it 'passes when the same messages' do
      actual_results_request =
        stub_request(
          :get,
          "#{inferno_host}/api/test_sessions/#{actual_results_session_id}/results"
        ).to_return(status: 200, body: [result_with_messages].to_json)
      expected_results_request =
        stub_request(
          :get,
          "#{inferno_host}/api/test_sessions/#{expected_results_session_id}/results"
        ).to_return(status: 200, body: [result_with_messages].to_json)

      options = { inferno_base_url: inferno_host, expected_results_session: expected_results_session_id,
                  compare_messages: true }
      expect do
        expect { described_class.new(actual_results_session_id, options).run }
          .to raise_error(an_instance_of(SystemExit).and(having_attributes(status: 0)))
      end.to output(/.+/).to_stdout
      expect(actual_results_request).to have_been_made.once
      expect(expected_results_request).to have_been_made.once
    end

    it 'pass when different numbers of messages but messages are not being compared' do
      actual_results_request =
        stub_request(
          :get,
          "#{inferno_host}/api/test_sessions/#{actual_results_session_id}/results"
        ).to_return(status: 200, body: [result_with_messages].to_json)
      result_with_messages[:messages] = []
      expected_results_request =
        stub_request(
          :get,
          "#{inferno_host}/api/test_sessions/#{expected_results_session_id}/results"
        ).to_return(status: 200, body: [result_with_messages].to_json)

      options = { inferno_base_url: inferno_host, expected_results_session: expected_results_session_id,
                  compare_messages: false }
      expect do
        expect { described_class.new(actual_results_session_id, options).run }
          .to raise_error(an_instance_of(SystemExit).and(having_attributes(status: 0)))
      end.to output(/.+/).to_stdout
      expect(actual_results_request).to have_been_made.once
      expect(expected_results_request).to have_been_made.once
    end

    it 'fails when different numbers of messages with strict_messages' do
      actual_results_request =
        stub_request(
          :get,
          "#{inferno_host}/api/test_sessions/#{actual_results_session_id}/results"
        ).to_return(status: 200, body: [result_with_messages].to_json)
      result_with_messages[:messages] = []
      expected_results_request =
        stub_request(
          :get,
          "#{inferno_host}/api/test_sessions/#{expected_results_session_id}/results"
        ).to_return(status: 200, body: [result_with_messages].to_json)

      options = { inferno_base_url: inferno_host, expected_results_session: expected_results_session_id,
                  compare_messages: true, strict_messages: true }
      expect do
        expect { described_class.new(actual_results_session_id, options).run }
          .to raise_error(an_instance_of(SystemExit).and(having_attributes(status: 3)))
      end.to output(/.+/).to_stdout
      expect(actual_results_request).to have_been_made.once
      expect(expected_results_request).to have_been_made.once
    end

    it 'fails when the same number of messages, but different ones, with strict_messages' do
      actual_results_request =
        stub_request(
          :get,
          "#{inferno_host}/api/test_sessions/#{actual_results_session_id}/results"
        ).to_return(status: 200, body: [result_with_messages].to_json)
      result_with_messages[:messages].last['message'] = 'different'
      expected_results_request =
        stub_request(
          :get,
          "#{inferno_host}/api/test_sessions/#{expected_results_session_id}/results"
        ).to_return(status: 200, body: [result_with_messages].to_json)

      options = { inferno_base_url: inferno_host, expected_results_session: expected_results_session_id,
                  compare_messages: true, strict_messages: true }
      expect do
        expect { described_class.new(actual_results_session_id, options).run }
          .to raise_error(an_instance_of(SystemExit).and(having_attributes(status: 3)))
      end.to output(/.+/).to_stdout
      expect(actual_results_request).to have_been_made.once
      expect(expected_results_request).to have_been_made.once
    end

    it 'fails when the same messages, but different type' do
      actual_results_request =
        stub_request(
          :get,
          "#{inferno_host}/api/test_sessions/#{actual_results_session_id}/results"
        ).to_return(status: 200, body: [result_with_messages].to_json)
      result_with_messages[:messages].last['type'] = 'error'
      expected_results_request =
        stub_request(
          :get,
          "#{inferno_host}/api/test_sessions/#{expected_results_session_id}/results"
        ).to_return(status: 200, body: [result_with_messages].to_json)

      options = { inferno_base_url: inferno_host, expected_results_session: expected_results_session_id,
                  compare_messages: true }
      expect do
        expect { described_class.new(actual_results_session_id, options).run }
          .to raise_error(an_instance_of(SystemExit).and(having_attributes(status: 3)))
      end.to output(/.+/).to_stdout
      expect(actual_results_request).to have_been_made.once
      expect(expected_results_request).to have_been_made.once
    end

    it 'succeeds when the same messages, but in a different order' do
      actual_results_request =
        stub_request(
          :get,
          "#{inferno_host}/api/test_sessions/#{actual_results_session_id}/results"
        ).to_return(status: 200, body: [result_with_messages].to_json)
      result_with_messages[:messages] =
        [result_with_messages[:messages][1], result_with_messages[:messages][0], result_with_messages[:messages][2]]
      expected_results_request =
        stub_request(
          :get,
          "#{inferno_host}/api/test_sessions/#{expected_results_session_id}/results"
        ).to_return(status: 200, body: [result_with_messages].to_json)

      options = { inferno_base_url: inferno_host, expected_results_session: expected_results_session_id,
                  compare_messages: true }
      expect do
        expect { described_class.new(actual_results_session_id, options).run }
          .to raise_error(an_instance_of(SystemExit).and(having_attributes(status: 0)))
      end.to output(/.+/).to_stdout
      expect(actual_results_request).to have_been_made.once
      expect(expected_results_request).to have_been_made.once
    end

    context 'when only warning or info messages differ' do
      let(:expected_body) do
        result_with_messages.merge(messages: result_with_messages[:messages].first(2)).to_json
      end
      let(:options) do
        { inferno_base_url: inferno_host, expected_results_session: expected_results_session_id,
          compare_messages: true }
      end

      before do
        stub_request(:get, "#{inferno_host}/api/test_sessions/#{actual_results_session_id}/results")
          .to_return(status: 200, body: [result_with_messages].to_json)
        stub_request(:get, "#{inferno_host}/api/test_sessions/#{expected_results_session_id}/results")
          .to_return(status: 200, body: "[#{expected_body}]")
      end

      # warn is silent when $VERBOSE is nil
      around do |example|
        verbose = $VERBOSE
        $VERBOSE = false
        example.run
      ensure
        $VERBOSE = verbose
      end

      it 'passes, reporting the results as not matched and the differences tolerated' do
        expect do
          expect do
            expect { described_class.new(actual_results_session_id, options).run }
              .to raise_error(an_instance_of(SystemExit).and(having_attributes(status: 0)))
          end.to output(/\A\{\n  "matched": false,\n  "passed": true,.*"matched": false,\n      "passed": true/m)
            .to_stdout
        end.to output(%r{Passed despite 1 warning/info message difference \(use --strict-messages}).to_stderr
      end

      it 'fails with strict_messages' do
        expect do
          expect { described_class.new(actual_results_session_id, options.merge(strict_messages: true)).run }
            .to raise_error(an_instance_of(SystemExit).and(having_attributes(status: 3)))
        end.to output(/"passed": false/).to_stdout
      end

      it 'writes the actual results and comparison files for an expected results file, and points to the CSV' do
        Dir.mktmpdir do |dir|
          expected_file = File.join(dir, 'script_expected.json')
          File.write(expected_file, "[#{expected_body}]")
          file_options = options.except(:expected_results_session).merge(expected_results_file: expected_file)

          csv_path = %r{#{Regexp.escape(dir)}/script_compared_results_[^/\n]+\.csv\n}
          expect do
            expect do
              expect { described_class.new(actual_results_session_id, file_options).run }
                .to raise_error(an_instance_of(SystemExit).and(having_attributes(status: 0)))
            end.to output(/"passed": true/).to_stdout
          end.to output(/difference \(use --strict-messages to fail on these\); see #{csv_path}/).to_stderr
          expect(Dir.glob(File.join(dir, 'script_actual_results_*.json')).length).to eq(1)
          expect(Dir.glob(File.join(dir, 'script_compared_results_*.csv')).length).to eq(1)
        end
      end
    end
  end

  describe 'when comparing result_message' do
    let(:result_with_result_messages) do
      {
        result_message: 'more details',
        result: 'pass',
        test_id: 'us_core_v610-us_core_v610_fhir_api-us_core_v610_patient-us_core_v610_patient_validation_test'
      }
    end

    it 'passes when no result_message' do
      result_with_result_messages.delete(:result_message)
      actual_results_request =
        stub_request(
          :get,
          "#{inferno_host}/api/test_sessions/#{actual_results_session_id}/results"
        ).to_return(status: 200, body: [result_with_result_messages].to_json)
      expected_results_request =
        stub_request(
          :get,
          "#{inferno_host}/api/test_sessions/#{expected_results_session_id}/results"
        ).to_return(status: 200, body: [result_with_result_messages].to_json)

      options = { inferno_base_url: inferno_host, expected_results_session: expected_results_session_id,
                  compare_result_message: true }
      expect do
        expect { described_class.new(actual_results_session_id, options).run }
          .to raise_error(an_instance_of(SystemExit).and(having_attributes(status: 0)))
      end.to output(/.+/).to_stdout
      expect(actual_results_request).to have_been_made.once
      expect(expected_results_request).to have_been_made.once
    end

    it 'passes when the same result_message' do
      actual_results_request =
        stub_request(
          :get,
          "#{inferno_host}/api/test_sessions/#{actual_results_session_id}/results"
        ).to_return(status: 200, body: [result_with_result_messages].to_json)
      expected_results_request =
        stub_request(
          :get,
          "#{inferno_host}/api/test_sessions/#{expected_results_session_id}/results"
        ).to_return(status: 200, body: [result_with_result_messages].to_json)

      options = { inferno_base_url: inferno_host, expected_results_session: expected_results_session_id,
                  compare_result_message: true }
      expect do
        expect { described_class.new(actual_results_session_id, options).run }
          .to raise_error(an_instance_of(SystemExit).and(having_attributes(status: 0)))
      end.to output(/.+/).to_stdout
      expect(actual_results_request).to have_been_made.once
      expect(expected_results_request).to have_been_made.once
    end

    it 'fails when one has result_message and the other does not' do
      actual_results_request =
        stub_request(
          :get,
          "#{inferno_host}/api/test_sessions/#{actual_results_session_id}/results"
        ).to_return(status: 200, body: [result_with_result_messages].to_json)
      result_with_result_messages.delete(:result_message)
      expected_results_request =
        stub_request(
          :get,
          "#{inferno_host}/api/test_sessions/#{expected_results_session_id}/results"
        ).to_return(status: 200, body: [result_with_result_messages].to_json)

      options = { inferno_base_url: inferno_host, expected_results_session: expected_results_session_id,
                  compare_result_message: true }
      expect do
        expect { described_class.new(actual_results_session_id, options).run }
          .to raise_error(an_instance_of(SystemExit).and(having_attributes(status: 3)))
      end.to output(/.+/).to_stdout
      expect(actual_results_request).to have_been_made.once
      expect(expected_results_request).to have_been_made.once
    end

    it 'fails when result_message is different' do
      actual_results_request =
        stub_request(
          :get,
          "#{inferno_host}/api/test_sessions/#{actual_results_session_id}/results"
        ).to_return(status: 200, body: [result_with_result_messages].to_json)
      result_with_result_messages[:result_message] = 'different'
      expected_results_request =
        stub_request(
          :get,
          "#{inferno_host}/api/test_sessions/#{expected_results_session_id}/results"
        ).to_return(status: 200, body: [result_with_result_messages].to_json)

      options = { inferno_base_url: inferno_host, expected_results_session: expected_results_session_id,
                  compare_result_message: true }
      expect do
        expect { described_class.new(actual_results_session_id, options).run }
          .to raise_error(an_instance_of(SystemExit).and(having_attributes(status: 3)))
      end.to output(/.+/).to_stdout
      expect(actual_results_request).to have_been_made.once
      expect(expected_results_request).to have_been_made.once
    end

    it 'passes when result_message is different but it is not being checked' do
      actual_results_request =
        stub_request(
          :get,
          "#{inferno_host}/api/test_sessions/#{actual_results_session_id}/results"
        ).to_return(status: 200, body: [result_with_result_messages].to_json)
      result_with_result_messages[:result_message] = 'different'
      expected_results_request =
        stub_request(
          :get,
          "#{inferno_host}/api/test_sessions/#{expected_results_session_id}/results"
        ).to_return(status: 200, body: [result_with_result_messages].to_json)

      options = { inferno_base_url: inferno_host, expected_results_session: expected_results_session_id,
                  compare_result_message: false }
      expect do
        expect { described_class.new(actual_results_session_id, options).run }
          .to raise_error(an_instance_of(SystemExit).and(having_attributes(status: 0)))
      end.to output(/.+/).to_stdout
      expect(actual_results_request).to have_been_made.once
      expect(expected_results_request).to have_been_made.once
    end
  end

  describe 'when using normalized_strings' do
    def stub_results(actual:, expected:)
      stub_request(:get, "#{inferno_host}/api/test_sessions/#{actual_results_session_id}/results")
        .to_return(status: 200, body: [actual].to_json)
      stub_request(:get, "#{inferno_host}/api/test_sessions/#{expected_results_session_id}/results")
        .to_return(status: 200, body: [expected].to_json)
    end

    let(:test_result_base) { { result: 'pass', test_id: 'test-id-1' } }
    let(:server_a) { 'http://server-a.example.com' }
    let(:server_b) { 'http://server-b.example.com' }

    it 'passes when result_messages differ only in a normalized string' do
      actual = test_result_base.merge(result_message: "Issuer must be #{server_b}")
      expected = test_result_base.merge(result_message: "Issuer must be #{server_a}")
      stub_results(actual:, expected:)

      options = { inferno_base_url: inferno_host, expected_results_session: expected_results_session_id,
                  compare_result_message: true, normalized_strings: [server_a, server_b] }
      expect do
        expect { described_class.new(actual_results_session_id, options).run }
          .to raise_error(an_instance_of(SystemExit).and(having_attributes(status: 0)))
      end.to output(/.+/).to_stdout
    end

    it 'passes when result_messages contain the URL-encoded form of a normalized string' do
      actual = test_result_base.merge(result_message: "Redirect: #{CGI.escape(server_b)}/callback")
      expected = test_result_base.merge(result_message: "Redirect: #{CGI.escape(server_a)}/callback")
      stub_results(actual:, expected:)

      options = { inferno_base_url: inferno_host, expected_results_session: expected_results_session_id,
                  compare_result_message: true, normalized_strings: [server_a, server_b] }
      expect do
        expect { described_class.new(actual_results_session_id, options).run }
          .to raise_error(an_instance_of(SystemExit).and(having_attributes(status: 0)))
      end.to output(/.+/).to_stdout
    end

    it 'fails when result_messages differ in a way not covered by the normalized strings' do
      actual = test_result_base.merge(result_message: "Issuer must be #{server_b}/extra-path")
      expected = test_result_base.merge(result_message: "Issuer must be #{server_a}")
      stub_results(actual:, expected:)

      options = { inferno_base_url: inferno_host, expected_results_session: expected_results_session_id,
                  compare_result_message: true, normalized_strings: [server_a, server_b] }
      expect do
        expect { described_class.new(actual_results_session_id, options).run }
          .to raise_error(an_instance_of(SystemExit).and(having_attributes(status: 3)))
      end.to output(/.+/).to_stdout
    end

    it 'applies to messages as well as result_message' do
      actual = test_result_base.merge(messages: [{ message: "Token issuer: #{server_b}", type: 'info' }])
      expected = test_result_base.merge(messages: [{ message: "Token issuer: #{server_a}", type: 'info' }])
      stub_results(actual:, expected:)

      options = { inferno_base_url: inferno_host, expected_results_session: expected_results_session_id,
                  compare_messages: true, normalized_strings: [server_a, server_b] }
      expect do
        expect { described_class.new(actual_results_session_id, options).run }
          .to raise_error(an_instance_of(SystemExit).and(having_attributes(status: 0)))
      end.to output(/.+/).to_stdout
    end

    it 'passes when messages only differ in normalized strings but would sort differently without normalization' do
      # 'aaa_server' sorts before the fixed message alphabetically ('a' < 'm')
      # 'zzz_server' sorts after the fixed message alphabetically ('z' > 'm')
      # Both normalize to '<NORMALIZED>' which sorts before the fixed message ('<' < 'm'),
      # so normalization-based sorting produces the same order for expected and actual.
      # Without normalization in sorting, the pairs are mismatched and the comparison fails.
      fixed_msg = 'Msg: m_something'
      expected = test_result_base.merge(messages: [
                                          { message: 'Msg: aaa_server/path', type: 'info' },
                                          { message: fixed_msg, type: 'info' }
                                        ])
      actual = test_result_base.merge(messages: [
                                        { message: 'Msg: zzz_server/path', type: 'info' },
                                        { message: fixed_msg, type: 'info' }
                                      ])
      stub_results(actual:, expected:)

      options = { inferno_base_url: inferno_host, expected_results_session: expected_results_session_id,
                  compare_messages: true, normalized_strings: ['aaa_server', 'zzz_server'] }
      expect do
        expect { described_class.new(actual_results_session_id, options).run }
          .to raise_error(an_instance_of(SystemExit).and(having_attributes(status: 0)))
      end.to output(/.+/).to_stdout
    end
  end

  describe '.results_for_storage' do
    let(:results) do
      [
        { 'test_group_id' => 'group-1', 'result' => 'pass', 'messages' => [], 'outputs' => [] },
        {
          'id' => 'result-id', 'created_at' => 'now', 'test_id' => 'test-1', 'test_session_id' => 'abc123',
          'test_run_id' => 'run-1', 'result' => 'fail', 'result_message' => 'failed for session abc123',
          'inputs' => [{ 'name' => 'url', 'value' => 'http://x/abc123', 'type' => 'text', 'title' => 'URL' },
                       { 'name' => 'auth', 'value' => { 'token' => 'abc123' }, 'type' => 'auth_info' },
                       { 'name' => 'big', 'value' => "Input is too large to display, please visit\nhttp://x/1\n" }],
          'outputs' => [{ 'name' => 'token', 'value' => 'abc', 'type' => 'text' }],
          'messages' => [{ 'id' => 'message-id', 'type' => 'error', 'message' => 'bad abc123', 'result_id' => 'r' }],
          'requests' => [{ 'id' => 'request-id', 'direction' => 'outgoing', 'verb' => 'get',
                           'url' => 'http://x/abc123?q=1', 'status' => 200, 'index' => 1, 'timestamp' => 'now' }]
        }
      ]
    end

    it 'keeps only compared fields, without test_session_id' do
      expect(described_class.results_for_storage(results)).to eq(
        [
          { 'test_group_id' => 'group-1', 'result' => 'pass' },
          {
            'test_id' => 'test-1', 'result' => 'fail', 'result_message' => 'failed for session abc123',
            'inputs' => [{ 'name' => 'auth', 'value' => '{"token":"abc123"}' },
                         { 'name' => 'big', 'value' => '<too large to compare>' },
                         { 'name' => 'url', 'value' => 'http://x/abc123' }],
            'outputs' => [{ 'name' => 'token', 'value' => 'abc' }],
            'messages' => [{ 'type' => 'error', 'message' => 'bad abc123' }],
            'requests' => [{ 'direction' => 'outgoing', 'verb' => 'get', 'url' => 'http://x/abc123?q=1',
                             'status' => 200 }]
          }
        ]
      )
    end

    it 'leaves out omitted fields' do
      stored = described_class.results_for_storage(results, [], omitted_fields: %w[result_message requests inputs])
      expect(stored.last).to eq(
        'test_id' => 'test-1', 'result' => 'fail',
        'outputs' => [{ 'name' => 'token', 'value' => 'abc' }],
        'messages' => [{ 'type' => 'error', 'message' => 'bad abc123' }]
      )
    end

    it 'applies normalized strings to result messages, messages, request URLs, and input and output values' do
      normalized_strings = [{ 'pattern' => 'abc123', 'replacement' => '<s.session_id>' }]
      stored = described_class.results_for_storage(results, normalized_strings).last

      expect(stored['result_message']).to eq('failed for session <s.session_id>')
      expect(stored['messages'].first['message']).to eq('bad <s.session_id>')
      expect(stored['requests'].first['url']).to eq('http://x/<s.session_id>?q=1')
      expect(stored['inputs'].map { |input| input['value'] })
        .to eq(['{"token":"<s.session_id>"}', '<too large to compare>', 'http://x/<s.session_id>'])
    end

    it 'stores results in the order the suite defines them in, each runnable before its groups and tests' do
      inner_group = { 'id' => 'suite-a-inner', 'tests' => [{ 'id' => 'suite-a-inner-1' }] }
      test_suite = {
        'id' => 'suite',
        'test_groups' => [
          { 'id' => 'suite-b', 'test_groups' => [], 'tests' => [{ 'id' => 'suite-b-2' }, { 'id' => 'suite-b-10' }] },
          { 'id' => 'suite-a', 'test_groups' => [inner_group], 'tests' => [{ 'id' => 'suite-a-1' }] }
        ]
      }
      ids = {
        'test_suite_id' => %w[suite], 'test_group_id' => %w[suite-b suite-a suite-a-inner],
        'test_id' => %w[suite-b-2 suite-b-10 suite-a-inner-1 suite-a-1]
      }
      results = ids.flat_map { |key, key_ids| key_ids.map { |id| { key => id, 'result' => 'pass' } } }
      stored = described_class.results_for_storage(results.reverse, test_suite:)

      expect(stored.map { |result| described_class.result_id(result) })
        .to eq(%w[suite suite-b suite-b-2 suite-b-10 suite-a suite-a-inner suite-a-inner-1 suite-a-1])
    end

    it 'stores results for runnables the suite does not define after the others, by id' do
      test_suite = { 'id' => 'suite', 'tests' => [{ 'id' => 'suite-z' }] }
      results = [{ 'test_id' => 'b', 'result' => 'pass' }, { 'test_id' => 'a', 'result' => 'pass' },
                 { 'test_id' => 'suite-z', 'result' => 'pass' }]
      stored = described_class.results_for_storage(results, test_suite:)

      expect(stored.map { |result| result['test_id'] }).to eq(%w[suite-z a b])
    end

    it 'stores lists in a stable order regardless of the order their entries were recorded in' do
      result = {
        'test_id' => 'test-1', 'result' => 'pass',
        'messages' => [{ 'type' => 'info', 'message' => 'a' }, { 'type' => 'warning', 'message' => 'b' },
                       { 'type' => 'error', 'message' => 'c' }, { 'type' => 'error', 'message' => 'b' }],
        'requests' => [{ 'direction' => 'outgoing', 'verb' => 'get', 'url' => 'http://x/2', 'status' => 200 },
                       { 'direction' => 'incoming', 'verb' => 'post', 'url' => 'http://x/1', 'status' => 201 },
                       { 'direction' => 'outgoing', 'verb' => 'get', 'url' => 'http://x/1', 'status' => 200 }],
        'outputs' => [{ 'name' => 'z', 'value' => '1' }, { 'name' => 'a', 'value' => '2' }]
      }
      reordered = result.transform_values { |value| value.is_a?(Array) ? value.reverse : value }
      stored = described_class.results_for_storage([result]).first

      expect(described_class.results_for_storage([reordered]).first).to eq(stored)
      expect(stored['messages'].map { |message| message.values_at('type', 'message') })
        .to eq([%w[error b], %w[error c], %w[warning b], %w[info a]])
      expect(stored['requests'].map { |request| request.values_at('direction', 'url') })
        .to eq([%w[incoming http://x/1], %w[outgoing http://x/1], %w[outgoing http://x/2]])
      expect(stored['outputs'].map { |output| output['name'] }).to eq(%w[a z])
    end

    it 'stores results that compare equal to the unnormalized results' do
      normalized_strings = [{ 'pattern' => 'abc123', 'replacement' => '<s.session_id>' }, '/q=\\d+/']
      stored = described_class.results_for_storage(results, normalized_strings)
      options = { compare_messages: true, compare_result_message: true, compare_requests: true, compare_io: true,
                  normalized_strings: }

      results.zip(stored).each do |actual, expected|
        id = actual['test_id'] || actual['test_group_id']
        expect(described_class::ComparedTestResult.new(id, expected, actual, options).same_result?).to be(true)
      end
    end

    it 'only treats input and output values as too large to compare' do
      large_text = "Output is too large to display, please visit\nhttp://x/1\nfor details\n"
      result = { 'test_id' => 't', 'result' => 'pass', 'messages' => [{ 'type' => 'info', 'message' => large_text }],
                 'outputs' => [{ 'name' => 'o', 'value' => large_text }] }
      stored = described_class.results_for_storage([result]).first

      expect(stored['messages'].first['message']).to eq(large_text)
      expect(stored['outputs'].first['value']).to eq('<too large to compare>')
    end

    it 'parses the rules once for all results' do
      normalized_strings = [{ 'pattern' => 'abc123', 'replacement' => '<s.session_id>' }, '/q=\\d+/']
      allow(described_class).to receive(:parse_normalize_entry).and_call_original
      described_class.results_for_storage(results, normalized_strings)
      expect(described_class).to have_received(:parse_normalize_entry).twice
    end

    it 'does not change results that are already stored' do
      normalized_strings = [{ 'pattern' => 'abc123', 'replacement' => '<s.session_id>' }, '/q=\\d+/']
      stored = described_class.results_for_storage(results, normalized_strings)
      expect(described_class.results_for_storage(stored, normalized_strings)).to eq(stored)
    end
  end

  describe described_class::Normalizer do
    it 'uses the default replacement when a rule has a null replacement' do
      expect(described_class.new([{ 'pattern' => '/abc/', 'replacement' => nil }]).normalize('a abc b'))
        .to eq('a <NORMALIZED> b')
    end
  end

  describe '.standard_normalized_strings' do
    let(:base_url) { 'http://localhost:4567' }
    let(:base_url_rule) do
      { 'patterns' => described_class.inferno_base_url_patterns(base_url), 'replacement' => '<INFERNO_BASE_URL>' }
    end

    it 'wraps the given rules in the default normalizations' do
      expect(described_class.standard_normalized_strings(['http://other.example.com'], base_url))
        .to eq([described_class::TIMESTAMP_NORMALIZATION, 'http://other.example.com', base_url_rule,
                described_class::RANDOM_64_CHAR_HEX_NORMALIZATION])
    end

    it 'returns only the given rules when default normalizations are off' do
      expect(described_class.standard_normalized_strings(['http://other.example.com'], base_url,
                                                         default_normalizations: false))
        .to eq(['http://other.example.com'])
    end

    ['', nil].each do |base_url|
      it "omits the base URL rule when the base URL is #{base_url.inspect}" do
        expect(described_class.standard_normalized_strings(nil, base_url))
          .to eq([described_class::TIMESTAMP_NORMALIZATION, described_class::RANDOM_64_CHAR_HEX_NORMALIZATION])
      end
    end

    it 'normalizes exactly 64 lowercase hex characters with the default random hex rule' do
      rule = [described_class::RANDOM_64_CHAR_HEX_NORMALIZATION]
      normalize = ->(str) { described_class::Normalizer.new(rule).normalize(str) }
      hex64 = SecureRandom.hex(32)

      expect(normalize.call("resume?id=#{hex64}&x=1")).to eq('resume?id=<RANDOM_64_CHAR_HEX>&x=1')
      expect(normalize.call(hex64[0, 63])).to eq(hex64[0, 63])
      expect(normalize.call("#{hex64}a")).to eq("#{hex64}a")
      expect(normalize.call('4b49a739d1eb115b3225f4cf9beb6d1b')).to eq('4b49a739d1eb115b3225f4cf9beb6d1b')
      expect(normalize.call(hex64.upcase)).to eq(hex64.upcase)
    end

    def normalized_strings_for_base_url(base_url)
      described_class.standard_normalized_strings([], base_url)
    end

    # [base URL, text, text after normalization]. Each row pins down one case of the base URL
    # normalization rule (see SessionCompare::BASE_URL_BOUNDARY); change a row only deliberately.
    base_url_cases = [
      # Continues the URL to the same server, or ends it
      ['http://localhost:4567', 'http://localhost:4567/x', '<INFERNO_BASE_URL>/x'],
      ['http://localhost:4567', 'http://localhost:4567?a=1', '<INFERNO_BASE_URL>?a=1'],
      ['http://localhost:4567', 'http://localhost:4567#f', '<INFERNO_BASE_URL>#f'],
      ['http://localhost:4567', 'http://localhost:4567', '<INFERNO_BASE_URL>'],
      ['http://localhost:4567', "'http://localhost:4567'", "'<INFERNO_BASE_URL>'"],
      ['http://localhost:4567', '"http://localhost:4567"', '"<INFERNO_BASE_URL>"'],
      ['http://localhost:4567', '(http://localhost:4567)', '(<INFERNO_BASE_URL>)'],
      ['http://localhost:4567', '<http://localhost:4567>', '<<INFERNO_BASE_URL>>'],
      ['http://localhost:4567', 'http://localhost:4567, next', '<INFERNO_BASE_URL>, next'],
      ['http://localhost:4567', 'http://localhost:4567; next', '<INFERNO_BASE_URL>; next'],
      ['http://localhost:4567', "http://localhost:4567\nnext", "<INFERNO_BASE_URL>\nnext"],
      ['http://localhost:4567', 'Redirected to http://localhost:4567.', 'Redirected to <INFERNO_BASE_URL>.'],
      ['http://localhost:4567', 'Redirect to http://localhost:4567: failed', 'Redirect to <INFERNO_BASE_URL>: failed'],
      ['http://localhost', 'Redirect to http://localhost: failed', 'Redirect to <INFERNO_BASE_URL>: failed'],
      ['https://h.example.com/suites', 'see https://h.example.com/suites: failed', 'see <INFERNO_BASE_URL>: failed'],
      # The scheme's default port, spelled out or not
      ['http://localhost', 'http://localhost/x', '<INFERNO_BASE_URL>/x'],
      ['http://localhost', 'http://localhost:80/x', '<INFERNO_BASE_URL>/x'],
      ['https://h.example.com/suites', 'https://h.example.com:443/suites/x', '<INFERNO_BASE_URL>/x'],
      ['http://localhost:80/inferno', 'http://localhost/inferno/x', '<INFERNO_BASE_URL>/x'],
      # A different server or resource
      ['http://localhost:4567', 'http://localhost:45678/x', 'http://localhost:45678/x'],
      ['http://localhost:4567', 'http://localhost:4567.evil.com/x', 'http://localhost:4567.evil.com/x'],
      ['http://localhost:4567', 'http://localhost:4567-x/y', 'http://localhost:4567-x/y'],
      ['http://localhost', 'http://localhost:4567/x', 'http://localhost:4567/x'],
      ['http://localhost', 'http://localhost.evil.com/x', 'http://localhost.evil.com/x'],
      ['http://localhost', 'http://localhost2/x', 'http://localhost2/x'],
      ['https://h.example.com/suites', 'https://h.example.com/suites.json', 'https://h.example.com/suites.json'],
      ['https://h.example.com/suites', 'https://h.example.com/suites2/x', 'https://h.example.com/suites2/x'],
      ['https://h.example.com/suites', 'https://h.example.com/suites-dev/x', 'https://h.example.com/suites-dev/x'],
      ['https://h.example.com/suites', 'https://h.example.com/suites%20x', 'https://h.example.com/suites%20x'],
      ['https://h.example.com/suites', 'https://h.example.com:8443/suites/x', 'https://h.example.com:8443/suites/x'],
      # URL-encoded, e.g., in a redirect_uri value
      ['http://localhost:4567', 'u=http%3A%2F%2Flocalhost%3A4567%2Fcb&x=1', 'u=<INFERNO_BASE_URL>%2Fcb&x=1'],
      ['http://localhost:4567', 'u=http%3A%2F%2Flocalhost%3A4567&x=1', 'u=<INFERNO_BASE_URL>&x=1'],
      ['http://localhost', 'u=http%3A%2F%2Flocalhost%3A80%2Fcb', 'u=<INFERNO_BASE_URL>%2Fcb'],
      ['http://localhost:4567', 'u=http%3A%2F%2Flocalhost%3A45678%2Fcb', 'u=http%3A%2F%2Flocalhost%3A45678%2Fcb'],
      ['http://localhost', 'u=http%3A%2F%2Flocalhost%3A4567%2Fcb', 'u=http%3A%2F%2Flocalhost%3A4567%2Fcb'],
      ['https://h.example.com/suites', 'u=https%3A%2F%2Fh.example.com%2Fsuites.json',
       'u=https%3A%2F%2Fh.example.com%2Fsuites.json'],
      # URL-encoded with lowercase percent-escapes (e.g., by .NET's HttpUtility.UrlEncode)
      ['http://localhost:4567', 'u=http%3a%2f%2flocalhost%3a4567%2fcb', 'u=<INFERNO_BASE_URL>%2fcb'],
      ['http://localhost', 'u=http%3a%2f%2flocalhost%3a80%2fcb', 'u=<INFERNO_BASE_URL>%2fcb'],
      ['https://h.example.com/suites', 'u=https%3a%2f%2fh.example.com%2fsuites%2fx', 'u=<INFERNO_BASE_URL>%2fx'],
      ['http://localhost:4567', 'u=http%3a%2f%2flocalhost%3a45678%2fcb', 'u=http%3a%2f%2flocalhost%3a45678%2fcb'],
      ['http://localhost', 'u=http%3a%2f%2flocalhost%3a4567%2fcb', 'u=http%3a%2f%2flocalhost%3a4567%2fcb'],
      # Known gaps, documented in the scripting execution docs: not normalized
      ['http://localhost:4567', 'HTTP://LOCALHOST:4567/x', 'HTTP://LOCALHOST:4567/x'],
      ['http://localhost:4567', 'http:\/\/localhost:4567\/x', 'http:\/\/localhost:4567\/x'],
      ['http://localhost:4567', 'host is localhost:4567', 'host is localhost:4567'],
      ['http://localhost:4567', 'u=http%253A%252F%252Flocalhost%253A4567', 'u=http%253A%252F%252Flocalhost%253A4567']
    ].freeze

    base_url_cases.each do |base_url, text, normalized|
      it "normalizes #{text.inspect} to #{normalized.inspect} for base URL #{base_url}" do
        expect(described_class::Normalizer.new(normalized_strings_for_base_url(base_url)).normalize(text))
          .to eq(normalized)
      end
    end

    it 'uses the base URL with and without its default port' do
      expect(described_class.inferno_base_url_forms('https://inferno.example.com/suites'))
        .to eq(['https://inferno.example.com:443/suites', 'https://inferno.example.com/suites'])
    end

    it 'only uses the base URL as given when it has a non-default port' do
      expect(described_class.inferno_base_url_forms('http://localhost:4567/inferno'))
        .to eq(['http://localhost:4567/inferno'])
    end

    it 'normalizes ISO 8601 timestamps with the default timestamp rule' do
      rule = [described_class::TIMESTAMP_NORMALIZATION]
      %w[2026-03-30T23:59:12-04:00 2026-03-02T22:36:46.497-05:00 2026-03-02T22:36:46Z 2026-03-02T22:36:46+0000]
        .each do |timestamp|
          expect(described_class::Normalizer.new(rule).normalize("issued #{timestamp}."))
            .to eq('issued <TIMESTAMP>.')
        end
    end
  end

  describe '.command_options' do
    it 'adds the default normalizations for the -I base URL around the given rules' do
      options = described_class.command_options({ inferno_base_url: "#{inferno_host}/", normalized_strings: ['abc'] })

      expect(options[:normalized_strings]).to eq(
        described_class.standard_normalized_strings(['abc'], inferno_host)
      )
      expect(options[:inferno_base_url]).to eq("#{inferno_host}/")
    end
  end

  describe '.read_expected_results' do
    def read_content(content)
      Dir.mktmpdir do |dir|
        file = File.join(dir, 'expected.json')
        File.write(file, content)
        described_class.read_expected_results(file)
      end
    end

    it 'returns the results when the file holds a JSON array of results' do
      expect(read_content([{ 'test_id' => 't', 'result' => 'pass' }].to_json))
        .to eq([[{ 'test_id' => 't', 'result' => 'pass' }], nil])
    end

    it 'returns an error when the file holds a JSON object or an array of non-objects' do
      [{ 'matched' => true }.to_json, '[1, 2]'].each do |content|
        expect(read_content(content)).to match([nil, /must contain a JSON array of results/])
      end
    end

    it 'returns an error when the file is not valid JSON' do
      expect(read_content('not json')).to match([nil, /is not valid JSON/])
    end

    it 'returns an error when the file cannot be read' do
      Dir.mktmpdir do |dir|
        expect(described_class.read_expected_results(dir)).to match([nil, /could not be read: .*directory/i])
      end
    end
  end

  describe '#expected_results' do
    it 'prints an error and exits 3 when the expected results file is malformed' do
      Dir.mktmpdir do |dir|
        file = File.join(dir, 'expected.json')
        File.write(file, { 'matched' => true }.to_json)
        compare = described_class.new(actual_results_session_id, { expected_results_file: file })

        expect do
          expect { compare.expected_results }
            .to raise_error(an_instance_of(SystemExit).and(having_attributes(status: 3)))
        end.to output(/must contain a JSON array of results/).to_stdout
      end
    end
  end

  describe '#compared_results' do
    it 'compares the results only once' do
      compare = described_class.new(actual_results_session_id, { inferno_base_url: inferno_host })
      allow(compare).to receive_messages(expected_results: expected_results_parsed,
                                         session_results: actual_results_parsed)
      allow(compare).to receive(:match_result_ids).and_call_original

      2.times { compare.results_match? }
      compare.compared_results_as_csv

      expect(compare).to have_received(:match_result_ids).once
    end

    it 'parses the rules once for all compared results' do
      normalized_strings = ['http://other.example.com', '/q=\\d+/']
      compare = described_class.new(actual_results_session_id, { inferno_base_url: inferno_host, compare_messages: true,
                                                                 normalized_strings: })
      allow(compare).to receive_messages(expected_results: expected_results_parsed,
                                         session_results: actual_results_parsed)
      allow(described_class).to receive(:parse_normalize_entry).and_call_original

      compare.results_match?
      compare.compared_results_as_csv

      expect(compare.compared_results.size).to be > 1
      expect(described_class).to have_received(:parse_normalize_entry).twice
    end

    it 'orders results as the suite defines them, including results on only one side' do
      test_suite = { 'id' => 'suite', 'tests' => [{ 'id' => 'c' }, { 'id' => 'b' }, { 'id' => 'a' }] }
      compare = described_class.new(actual_results_session_id, { inferno_base_url: inferno_host })
      allow(compare).to receive_messages(expected_results: [{ 'test_id' => 'a', 'result' => 'pass' }],
                                         session_results: [{ 'test_id' => 'b', 'result' => 'pass' },
                                                           { 'test_id' => 'a', 'result' => 'pass' },
                                                           { 'test_id' => 'c', 'result' => 'pass' }],
                                         session_details: { 'test_suite' => test_suite })

      expect(compare.compared_results.map(&:id)).to eq(%w[c b a])
    end
  end

  describe '#save_actual_results_to_file' do
    # The reverse of the order the results are returned in, so that the written order shows it's used.
    let(:test_suite) do
      { 'id' => 'suite',
        'tests' => actual_results_parsed.reverse.map { |result| { 'id' => described_class.result_id(result) } } }
    end

    it 'writes the actual results in stored form next to the expected results file' do
      Dir.mktmpdir do |dir|
        expected_file = File.join(dir, 'script_expected.json')
        normalized_strings = [{ 'pattern' => actual_results_session_id, 'replacement' => '<s.session_id>' }]
        compare = described_class.new(actual_results_session_id, { expected_results_file: expected_file,
                                                                   normalized_strings: })
        allow(compare).to receive_messages(session_results: actual_results_parsed,
                                           session_details: { 'test_suite' => test_suite })

        compare.save_actual_results_to_file

        written = Dir.glob(File.join(dir, 'script_actual_results_*.json'))
        expect(written.length).to eq(1)
        expect(JSON.parse(File.read(written.first)))
          .to eq(described_class.results_for_storage(actual_results_parsed, normalized_strings, test_suite:))
        expect(File.read(written.first)).to_not include(actual_results_session_id)
        expect(File.read(written.first)).to end_with("]\n")
      end
    end

    it 'leaves out the given omitted_fields' do
      Dir.mktmpdir do |dir|
        expected_file = File.join(dir, 'script_expected.json')
        compare = described_class.new(actual_results_session_id, { expected_results_file: expected_file,
                                                                   omitted_fields: %w[requests] })
        allow(compare).to receive_messages(session_results: actual_results_parsed,
                                           session_details: { 'test_suite' => test_suite })

        compare.save_actual_results_to_file

        written = JSON.parse(File.read(Dir.glob(File.join(dir, 'script_actual_results_*.json')).first))
        expect(written).to eq(described_class.results_for_storage(actual_results_parsed, [],
                                                                  omitted_fields: %w[requests], test_suite:))
        expect(written.flat_map(&:keys)).to_not include('requests')
      end
    end
  end

  describe '#tolerated_differences_summary' do
    let(:compare) { described_class.new(actual_results_session_id, { inferno_base_url: inferno_host }) }

    def stub_tolerated_counts(*counts)
      compared_results = counts.map do |count|
        instance_double(described_class::ComparedTestResult, tolerated_message_difference_count: count)
      end
      allow(compare).to receive(:compared_results).and_return(compared_results)
    end

    it 'counts the tolerated differences of every result' do
      stub_tolerated_counts(1, 0, 2)
      expect(compare.tolerated_differences_summary)
        .to eq('Passed despite 3 warning/info message differences (use --strict-messages to fail on these)')
    end

    it 'uses the singular for one difference and points to the comparison file when given' do
      stub_tolerated_counts(1)
      expect(compare.tolerated_differences_summary('/tmp/compared.csv'))
        .to eq('Passed despite 1 warning/info message difference (use --strict-messages to fail on these); ' \
               'see /tmp/compared.csv')
    end
  end

  describe described_class::ComparedTestResult do
    let(:base_result) do
      { 'result' => 'pass', 'test_id' => 'test-id-1' }
    end

    def make_result(messages)
      base_result.merge('messages' => messages)
    end

    def compared(expected, actual, options = {})
      described_class.new('test-id-1', expected, actual, options)
    end

    describe '#format_messages_for_csv' do
      context 'when messages repeat' do
        it 'collapses consecutive identical messages into a single line with a count' do
          msg = { 'message' => 'something wrong', 'type' => 'warning' }
          result = make_result([msg, msg, msg])
          r = compared(result, result)
          expect(r.format_messages_for_csv(result)).to eq('(3) - (warning) "something wrong"')
        end

        it 'does not add a count for a single occurrence' do
          msg = { 'message' => 'something wrong', 'type' => 'warning' }
          result = make_result([msg])
          r = compared(result, result)
          expect(r.format_messages_for_csv(result)).to eq('- (warning) "something wrong"')
        end

        it 'collapses runs independently' do
          msg_a = { 'message' => 'aaa issue', 'type' => 'info' }
          msg_b = { 'message' => 'bbb issue', 'type' => 'info' }
          result = make_result([msg_a, msg_a, msg_b, msg_b, msg_b])
          r = compared(result, result)
          expect(r.format_messages_for_csv(result)).to eq("(2) - (info) \"aaa issue\"\n(3) - (info) \"bbb issue\"")
        end
      end

      context 'with only_different_messages option' do
        it 'hides matching messages' do
          matching = { 'message' => 'fine', 'type' => 'info' }
          extra    = { 'message' => 'aaa extra', 'type' => 'info' }
          expected = make_result([matching])
          actual   = make_result([extra, matching])
          r = compared(expected, actual, { only_different_messages: true })
          expect(r.format_messages_for_csv(expected)).to eq('')
          expect(r.format_messages_for_csv(actual)).to eq('! (info) "aaa extra"')
        end

        it 'still shows mismatched messages' do
          msg_a = { 'message' => 'aaa message', 'type' => 'info' }
          msg_b = { 'message' => 'bbb message', 'type' => 'info' }
          expected = make_result([msg_a])
          actual   = make_result([msg_b])
          r = compared(expected, actual, { only_different_messages: true })
          expect(r.format_messages_for_csv(expected)).to eq('! (info) "aaa message"')
          expect(r.format_messages_for_csv(actual)).to eq('! (info) "bbb message"')
        end
      end
    end

    describe '#to_h' do
      it 'shows both sides of result messages and messages normalized' do
        options = { compare_result_message: true, compare_messages: true, normalized_strings: ['http://x'] }
        expected = base_result.merge('result_message' => 'see <NORMALIZED>/a',
                                     'messages' => [{ 'type' => 'info', 'message' => 'at <NORMALIZED>/b' }])
        actual = base_result.merge('result_message' => 'see http://x/a',
                                   'messages' => [{ 'type' => 'info', 'message' => 'at http://x/b' }])
        hash = compared(expected, actual, options).to_h

        expect(hash[:expected_result_message]).to eq(hash[:actual_result_message])
        expect(hash[:expected_messages]).to eq(hash[:actual_messages])
        expect(hash[:actual_messages]).to eq([{ 'type' => 'info', 'message' => 'at <NORMALIZED>/b' }])
      end
    end

    describe 'request comparison' do
      def request(url, direction: 'outgoing', verb: 'get', status: 200)
        { 'id' => SecureRandom.uuid, 'direction' => direction, 'verb' => verb, 'url' => url,
          'status' => status, 'timestamp' => Time.now.iso8601, 'index' => rand(1000) }
      end

      def with_requests(*requests)
        base_result.merge('requests' => requests)
      end

      let(:options) { { compare_requests: true } }

      it 'matches when requests differ only in id, index, and timestamp' do
        expected = with_requests(request('http://localhost:4567/inferno/custom/demo/resume?xyz=abc'))
        actual = with_requests(request('http://localhost:4567/inferno/custom/demo/resume?xyz=abc'))
        expect(compared(expected, actual, options).same_result?).to be(true)
      end

      it 'does not match when only the host differs unless the host is normalized' do
        expected = with_requests(request('http://localhost:4567/inferno/custom/demo/resume'))
        actual = with_requests(request('https://inferno.example.com/inferno/custom/demo/resume'))
        normalizing_options = options.merge(normalized_strings: ['/https?:\/\/[^\/]+/'])
        expect(compared(expected, actual, options).same_result?).to be(false)
        expect(compared(expected, actual, normalizing_options).same_result?).to be(true)
      end

      it 'matches regardless of request order' do
        first = request('http://server/fhir/Patient/1')
        second = request('http://server/fhir/Patient/2')
        expect(compared(with_requests(first, second), with_requests(second, first), options).same_result?)
          .to be(true)
      end

      it 'does not match when a request is missing' do
        expected = with_requests(request('http://server/fhir/Patient/1'), request('http://server/fhir/Patient/2'))
        actual = with_requests(request('http://server/fhir/Patient/1'))
        expect(compared(expected, actual, options).same_result?).to be(false)
      end

      it 'does not match when a request is repeated' do
        expected = with_requests(request('http://server/fhir/Patient/1'))
        actual = with_requests(request('http://server/fhir/Patient/1'), request('http://server/fhir/Patient/1'))
        expect(compared(expected, actual, options).same_result?).to be(false)
      end

      it 'does not match when the URL, verb, direction, or status differ' do
        expected = with_requests(request('http://server/fhir/Patient?name=a'))
        [
          request('http://server/fhir/Observation?name=a'),
          request('http://server/fhir/Patient?name=b'),
          request('http://server/fhir/Patient?name=a', verb: 'post'),
          request('http://server/fhir/Patient?name=a', direction: 'incoming'),
          request('http://server/fhir/Patient?name=a', status: 404)
        ].each do |different|
          expect(compared(expected, with_requests(different), options).same_result?).to be(false)
        end
      end

      it 'applies normalized strings to the URL' do
        expected = with_requests(request('http://server/redirect?code=abc123&state=1'))
        actual = with_requests(request('http://server/redirect?code=xyz789&state=1'))
        normalizing_options = options.merge(normalized_strings: ['/code=[a-z0-9]+/'])
        expect(compared(expected, actual, options).same_result?).to be(false)
        expect(compared(expected, actual, normalizing_options).same_result?).to be(true)
      end

      it 'ignores requests when compare_requests is not set' do
        expected = with_requests(request('http://server/fhir/Patient/1'))
        expect(compared(expected, with_requests, {}).same_result?).to be(true)
      end

      it 'treats a result without requests the same as one with no requests' do
        expect(compared(base_result, with_requests, options).same_result?).to be(true)
      end

      it 'formats requests for CSV, marking mismatches' do
        expected = with_requests(request('http://server/fhir/Patient/1'), request('http://server/fhir/Patient/2'))
        actual = with_requests(request('http://server/fhir/Patient/1', status: 500),
                               request('http://server/fhir/Patient/2'))
        r = compared(expected, actual, options)
        expect(r.format_unordered_comparisons_for_csv(r.request_comparisons, :expected))
          .to eq("! outgoing GET http://server/fhir/Patient/1 200\n- outgoing GET http://server/fhir/Patient/2 200")
        expect(r.format_unordered_comparisons_for_csv(r.request_comparisons, :actual))
          .to eq("! outgoing GET http://server/fhir/Patient/1 500\n- outgoing GET http://server/fhir/Patient/2 200")
        expect(r.comparison_csv_row.last(3).first).to be(true)
      end

      it 'hides matching requests in CSV with only_different_messages' do
        expected = with_requests(request('http://server/fhir/Patient/1'), request('http://server/fhir/Patient/2'))
        actual = with_requests(request('http://server/fhir/Patient/2'))
        r = compared(expected, actual, options.merge(only_different_messages: true))
        expect(r.format_unordered_comparisons_for_csv(r.request_comparisons, :expected))
          .to eq('! outgoing GET http://server/fhir/Patient/1 200')
        expect(r.format_unordered_comparisons_for_csv(r.request_comparisons, :actual)).to eq('')
      end
    end

    describe 'input and output comparison' do
      def io(name, value)
        { 'name' => name, 'value' => value, 'type' => 'text' }
      end

      def with_io(inputs: [], outputs: [])
        base_result.merge('inputs' => inputs, 'outputs' => outputs)
      end

      let(:options) { { compare_io: true } }

      it 'matches when names and values match, regardless of order or other fields' do
        expected = with_io(inputs: [io('a', '1'), io('b', '2')], outputs: [io('c', '3')])
        actual = with_io(inputs: [io('b', '2').merge('type' => 'textarea'), io('a', '1')], outputs: [io('c', '3')])
        expect(compared(expected, actual, options).same_result?).to be(true)
      end

      it 'does not match when a value differs, an entry is missing, or an input becomes an output' do
        expected = with_io(inputs: [io('a', '1')], outputs: [io('c', '3')])
        [
          with_io(inputs: [io('a', '2')], outputs: [io('c', '3')]),
          with_io(inputs: [io('a', '1')]),
          with_io(inputs: [io('a', '1'), io('c', '3')])
        ].each do |different|
          expect(compared(expected, different, options).same_result?).to be(false)
        end
      end

      it 'compares non-string values as JSON' do
        expected = with_io(inputs: [io('auth', { 'auth_type' => 'public' })])
        actual = with_io(inputs: [io('auth', '{"auth_type":"public"}')])
        expect(compared(expected, actual, options).same_result?).to be(true)
      end

      it 'applies normalized strings to the values' do
        expected = with_io(outputs: [io('url', 'http://localhost:4567/inferno/resume')])
        actual = with_io(outputs: [io('url', 'https://inferno.example.com/inferno/resume')])
        normalizing_options = options.merge(normalized_strings: ['/https?:\/\/[^\/]+/'])
        expect(compared(expected, actual, options).same_result?).to be(false)
        expect(compared(expected, actual, normalizing_options).same_result?).to be(true)
      end

      it 'compares large values only by being large, since their placeholder link varies by run' do
        large = lambda do |host, result_id|
          "Input is too large to display, please visit\n" \
            "#{host}/api/test_sessions/abc/results/#{result_id}/io/inputs/patient_json\nfor details\n"
        end
        expected = with_io(inputs: [io('patient_json', large.call('http://localhost:4567/inferno', '1111'))])
        actual = with_io(inputs: [io('patient_json', large.call('https://inferno.example.com', '2222'))])
        expect(compared(expected, actual, options).same_result?).to be(true)
        expect(compared(expected, with_io(inputs: [io('patient_json', '{}')]), options).same_result?).to be(false)
      end

      it 'ignores inputs and outputs when compare_io is not set' do
        expected = with_io(inputs: [io('a', '1')])
        expect(compared(expected, with_io, {}).same_result?).to be(true)
      end

      it 'formats inputs and outputs for CSV, marking mismatches' do
        expected = with_io(inputs: [io('a', '1')], outputs: [io('c', '3')])
        actual = with_io(inputs: [io('a', '2')], outputs: [io('c', '3')])
        r = compared(expected, actual, options)
        expect(r.format_unordered_comparisons_for_csv(r.io_comparisons, :expected))
          .to eq("! input a: 1\n- output c: 3")
        expect(r.format_unordered_comparisons_for_csv(r.io_comparisons, :actual))
          .to eq("! input a: 2\n- output c: 3")
        expect(r.comparison_csv_row.last(3).first).to be(true)
      end

      it 'keeps each multi-line input or output value on one line in the CSV' do
        expected = with_io(inputs: [io('a', "line 1\r\nline 2\n\tindented")], outputs: [io('c', '3')])
        r = compared(expected, expected, options)
        expect(r.format_unordered_comparisons_for_csv(r.io_comparisons, :expected))
          .to eq("- input a: line 1\\nline 2\\n\\tindented\n- output c: 3")
      end

      it 'shows a literal backslash-n differently from a line break in the CSV' do
        expected = with_io(outputs: [io('c', "a\nb")])
        actual = with_io(outputs: [io('c', 'a\nb')])
        r = compared(expected, actual, options)
        expect(r.format_unordered_comparisons_for_csv(r.io_comparisons, :expected)).to eq('! output c: a\nb')
        expect(r.format_unordered_comparisons_for_csv(r.io_comparisons, :actual)).to eq('! output c: a\\\\nb')
      end
    end

    describe '#passed?' do
      let(:options) { { compare_messages: true, compare_result_message: true } }
      let(:expected) do
        base_result.merge('result_message' => 'done',
                          'messages' => [{ 'type' => 'error', 'message' => 'bad' },
                                         { 'type' => 'warning', 'message' => 'iffy' }])
      end

      it 'passes when warning and info messages are missing or additional on either side' do
        actual = expected.merge('messages' => [{ 'type' => 'error', 'message' => 'bad' },
                                               { 'type' => 'info', 'message' => 'new' }])
        result = compared(expected, actual, options)
        expect([result.same_result?, result.passed?]).to eq([false, true])
        expect(result.tolerated_message_difference_count).to eq(2)
      end

      it 'fails when an error message differs' do
        actual = expected.merge('messages' => [{ 'type' => 'warning', 'message' => 'iffy' }])
        expect(compared(expected, actual, options).passed?).to be(false)
      end

      it 'fails when a message of an unknown type differs' do
        actual = expected.merge('messages' => expected['messages'] + [{ 'type' => 'notice', 'message' => 'new' }])
        expect(compared(expected, actual, options).passed?).to be(false)
      end

      it 'fails when a warning becomes an error' do
        actual = expected.merge('messages' => [{ 'type' => 'error', 'message' => 'bad' },
                                               { 'type' => 'error', 'message' => 'iffy' }])
        expect(compared(expected, actual, options).passed?).to be(false)
      end

      it 'fails when warning messages differ and another compared field differs' do
        actual = expected.merge('result_message' => 'other', 'messages' => expected['messages'].first(1))
        expect(compared(expected, actual, options).passed?).to be(false)
      end

      it 'fails when warning messages differ and the result differs' do
        actual = expected.merge('result' => 'fail', 'messages' => expected['messages'].first(1))
        expect(compared(expected, actual, options).passed?).to be(false)
      end

      it 'fails when warning messages differ with strict_messages' do
        actual = expected.merge('messages' => expected['messages'].first(1))
        expect(compared(expected, actual, options.merge(strict_messages: true)).passed?).to be(false)
      end

      it 'fails for a result on only one side' do
        expect(compared(expected, nil, options).passed?).to be(false)
      end

      it 'counts no tolerated differences when the results match' do
        result = compared(expected, expected, options)
        expect([result.passed?, result.tolerated_message_difference_count]).to eq([true, 0])
      end

      it 'includes whether the result passed in its hash' do
        actual = expected.merge('messages' => expected['messages'].first(1))
        expect(compared(expected, actual, options).to_h).to include(matched: false, passed: true)
      end
    end
  end
end
