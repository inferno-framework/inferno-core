RSpec.describe Inferno::TestRunner do
  let(:runner) { described_class.new(test_session:, test_run:) }
  let(:test_session) { repo_create(:test_session, test_suite_id: 'demo') }
  let(:session_data_repo) { Inferno::Repositories::SessionData.new }
  let(:results_repo) { Inferno::Repositories::Results.new }

  def error_results_message(error_results)
    error_results.map do |r|
      "#{r.runnable.title}: #{r.result_message}"
    end.join("\n")
  end

  describe 'when running a test with conditional inputs' do
    before(:context) do
      Inferno::Repositories::Tests.new.insert(
        Class.new(Inferno::Entities::Test) do
          id 'conditional_input_test'
          input :mode, optional: true
          input :details, enable_when: { input_name: 'mode', value: 'option_a' }

          run { pass }
        end
      )
      Inferno::Repositories::Tests.new.insert(
        Class.new(Inferno::Entities::Test) do
          id 'checkbox_conditional_input_test'
          input :selections, type: 'checkbox', optional: true,
                             options: { list_options: [{ label: 'A', value: 'a' }, { label: 'B', value: 'b' }] }
          input :details, enable_when: { input_name: 'selections', value: '["a","b"]' }

          run { pass }
        end
      )
    end

    let(:conditional_input_test) { Inferno::Repositories::Tests.new.find('conditional_input_test') }
    let(:test_run) do
      repo_create(:test_run, runnable: { test_id: conditional_input_test.id }, test_session_id: test_session.id)
    end

    before do
      session_data_repo.save(
        test_session_id: test_session.id,
        name: 'mode',
        value: mode,
        type: 'radio'
      )
    end

    context 'when the conditional input is disabled' do
      let(:mode) { 'option_b' }

      it 'runs without its value' do
        expect(runner.run(conditional_input_test).result).to eq('pass')
      end
    end

    context 'when the conditional input is enabled' do
      let(:mode) { 'option_a' }

      it 'skips without its value' do
        result = runner.run(conditional_input_test)

        expect(result.result).to eq('skip')
        expect(result.result_message).to include("Input 'details' is nil")
      end
    end

    context 'when a checkbox group enables a required input' do
      let(:checkbox_test) { Inferno::Repositories::Tests.new.find('checkbox_conditional_input_test') }
      let(:test_run) do
        repo_create(:test_run, runnable: { test_id: checkbox_test.id }, test_session_id: test_session.id)
      end
      let(:mode) { 'option_b' }

      it 'skips without the required input regardless of selection order' do
        session_data_repo.save(
          test_session_id: test_session.id, name: 'selections', value: %w[b a], type: 'checkbox'
        )

        expect(runner.run(checkbox_test).result).to eq('skip')
      end
    end
  end

  describe 'when running demo group' do
    let(:test_run) do
      repo_create(:test_run, runnable: { test_group_id: group.id }, test_session_id: test_session.id)
    end
    let(:base_url) { 'http://hapi.fhir.org/baseR4' }
    let(:patient_id) { 1215072 }
    let(:group) { Inferno::Repositories::TestGroups.new.find('demo-simple_group') }
    let(:patient) { FHIR::Patient.new(id: patient_id) }
    let(:observation_bundle) do
      FHIR::Bundle.new(
        entry: [
          {
            resource: FHIR::Observation.new(id: 123)
          }
        ]
      )
    end

    before do
      stub_request(:get, "#{base_url}/Patient/#{patient_id}")
        .to_return(status: 200, body: patient.to_json)
      stub_request(:get, "#{base_url}/Observation")
        .with(query: { 'patient' => patient_id })
        .to_return(status: 200, body: observation_bundle.to_json)
      stub_request(:post, "#{ENV.fetch('FHIR_RESOURCE_VALIDATOR_URL')}/validate")
        .with(query: hash_including({}))
        .to_return(status: 200, body: FHIR::OperationOutcome.new.to_json)
      stub_request(:get, 'http://example.com')
        .to_return(status: 200)
      { url: base_url, patient_id: }.each do |name, value|
        session_data_repo.save(
          test_session_id: test_session.id,
          name:,
          value:,
          type: 'text'
        )
        stub_request(:get, base_url)
          .to_return(status: 200, body: '', headers: {})
      end
    end

    it 'runs' do
      expect do
        runner.start
      end.to_not raise_error
    end

    it 'creates results' do
      test_count = group.test_count

      results = runner.start

      # Plus two for the group results
      expect(results.length).to eq(test_count + 2)
    end

    it 'only contains no "error" results apart from the "locked input" and "error test"' do
      results = runner.start
      error_results =
        results
          .reject { |result| result.test&.title == 'locked input' }
          .reject { |result| result.test&.title == 'error test' }
          .reject { |result| result.runnable < Inferno::Entities::TestGroup }
          .select { |result| result.result == 'error' }

      expect(error_results).to be_empty, error_results_message(error_results)
    end

    it 'includes output types in the results' do
      results = runner.start

      result_outputs =
        results
          .map(&:output_json)
          .compact
          .map { |output_json| JSON.parse(output_json) }
          .select(&:present?)
          .flatten

      result_outputs.each do |output|
        expect(output['type']).to be_present
      end
    end

    it 'wraps each test with #around_test' do
      wrapped = []
      allow(runner).to receive(:around_test).and_wrap_original do |_original, test, &block|
        wrapped << test
        block.call
      end

      results = runner.start
      test_results = results.select { |result| result.runnable < Inferno::Entities::Test }

      expect(wrapped).to_not be_empty
      expect(wrapped).to all(be < Inferno::Entities::Test)
      expect(wrapped.length).to eq(test_results.length)
    end
  end

  describe '#around_test' do
    let(:test_run) do
      repo_create(:test_run, runnable: { test_group_id: 'demo-simple_group' }, test_session_id: test_session.id)
    end

    it 'yields by default' do
      expect { |block| runner.around_test(nil, &block) }.to yield_control
    end

    it 'returns the value of the block by default' do
      expect(runner.around_test(nil) { :test_result }).to eq(:test_result)
    end
  end

  describe 'when running wait group' do
    let(:test_run) do
      repo_create(:test_run, runnable: { test_group_id: group.id }, test_session_id: test_session.id)
    end
    let(:group) { Inferno::Repositories::TestGroups.new.find('demo-wait_group') }

    it 'gives a wait result' do
      result = runner.run(group)

      expect(result.result).to eq('wait')
    end

    it 'does not run the last test' do
      runner.run(group)

      results = results_repo.current_results_for_test_session(test_session.id)

      expect(results.length).to eq(3)
    end

    it 'marks the test run as waiting and persists the wait result together' do
      runner.run(group)

      updated_run = Inferno::Repositories::TestRuns.new.find(test_run.id)
      wait_result = results_repo.current_results_for_test_session(test_session.id).find { |r| r.result == 'wait' }

      expect(updated_run.status).to eq('waiting')
      expect(updated_run.identifier).to be_present
      expect(wait_result).to be_present
    end
  end

  describe 'when a request can not be loaded' do
    let(:test_run) do
      repo_create(:test_run, runnable: { test_group_id: group.id }, test_session_id: test_session.id)
    end
    let(:group) { DemoIG_STU1::DemoGroup }

    it 'generates a skip result' do
      test = DemoIG_STU1::DemoGroup.tests.find { |group_test| group_test.title == 'use named fhir request' }

      runner.run(test)

      results = results_repo.current_results_for_test_session(test_session.id)

      expect(results.length).to eq(1)
      expect(results.first.result).to eq('skip')
    end
  end

  describe 'when suite options are used' do
    let(:test_run) do
      repo_create(:test_run, runnable: { test_suite_id: suite.id }, test_session_id: test_session.id)
    end

    let(:suite) { OptionsSuite::Suite }

    let(:inputs) do
      [
        { v1_input: 'v1_input_value' },
        { v2_input: 'v2_input_value' },
        { all_versions_input: 'all_versions_input_value' }
      ]
    end

    before do
      inputs.each do |input|
        input.each do |name, value|
          session_data_repo.save(
            test_session_id: test_session.id,
            name:,
            value:,
            type: 'text'
          )
        end
      end
    end

    it 'only runs groups which should be included based on options' do
      test_session.suite_options = [Inferno::DSL::SuiteOption.new(id: :ig_version, value: '1')]

      runner.run(suite)

      results = results_repo.current_results_for_test_session(test_session.id)

      expect(results.length).to eq(10)

      runnable_ids = results.map(&:runnable).map(&:id)

      expect(runnable_ids).to all(exclude('v2'))
    end

    it 'makes suite options available to tests' do
      test_session.suite_options = [Inferno::DSL::SuiteOption.new(id: :ig_version, value: '1')]

      runner.run(suite)

      results = results_repo.current_results_for_test_session(test_session.id).map(&:result)

      expect(results).to all(eq('pass'))
    end
  end

  describe 'when running an empty group' do
    let(:test_session) { repo_create(:test_session, test_suite_id: 'infra_test') }
    let(:empty_group) { InfrastructureTest::EmptyGroup }
    let(:test_run) do
      repo_create(
        :test_run,
        runnable: { test_group_id: empty_group.id },
        test_session:
      )
    end

    it 'results in omit' do
      result = runner.run(empty_group)

      expect(result.result).to eq('omit')
      expect(result.result_message).to eq('No tests defined')
    end
  end

  describe 'when running runnable with mixed required and optional children' do
    let(:suite) { InfrastructureTest::Suite }
    let(:required_groups) { suite.children.select(&:required?) }
    let(:test_run) do
      repo_create(:test_run, runnable: { test_suite_id: suite.id }, test_session_id: test_session.id)
    end

    it 'updates the runnable result when all required children have run' do
      required_groups.each { |group| runner.run(group) }

      expect(runner.run_results[suite.id]).to be_present
    end

    it 'does not update the runnable result when all required children have not run' do
      runner.run(required_groups.first)
      expect(runner.run_results[suite.id]).to be_nil
    end
  end

  describe 'when custom result block provided to the runnable' do
    let(:suite) { CustomResult::Suite }
    let(:required_groups) { suite.children.select(&:required?) }
    let(:test_run) do
      repo_create(:test_run, runnable: { test_suite_id: suite.id }, test_session_id: test_session.id)
    end

    it 'updates the runnable result when all its children have run' do
      runner.run(suite)

      expect(runner.run_results[suite.id]).to be_present
    end

    it 'does not update the runnable result when all its children have not run' do
      required_groups.each { |group| runner.run(group) }
      expect(runner.run_results[suite.id]).to be_nil
    end
  end

  describe '#start' do
    let(:test_run) do
      repo_create(:test_run, runnable: { test_group_id: 'demo-easily_cancelled_test' },
                             test_session_id: test_session.id, status: 'queued')
    end

    it 'does not run a run whose status changed after it was read' do
      Inferno::Repositories::TestRuns.new.mark_as_done(test_run.id)

      expect(runner.start).to eq([])
      expect(Inferno::Repositories::Results::Model.where(test_run_id: test_run.id).count).to eq(0)
    end

    it 'cancels a run that was cancelled after it was read' do
      test_runs_repo = Inferno::Repositories::TestRuns.new
      test_runs_repo.mark_as_cancelling(test_run.id, 'queued')

      results = runner.start

      expect(results).to_not be_empty
      expect(results.map(&:result)).to all(eq('cancel'))
      expect(test_runs_repo.status_for_test_run(test_run.id)).to eq('done')
    end
  end

  describe '.end_unfinished_run' do
    let(:suite) { Inferno::Repositories::TestSuites.new.find('demo') }
    let(:test_runs_repo) { Inferno::Repositories::TestRuns.new }

    def group(id)
      Inferno::Repositories::TestGroups.new.find(id)
    end

    def run_of(runnable, status: 'running')
      repo_create(:test_run, runnable: runnable.reference_hash, test_session_id: test_session.id, status:)
    end

    def record(test_run, runnable, result = 'pass')
      repo_create(:result, test_run:, test_session:, runnable: runnable.reference_hash, result:)
    end

    def results_in(test_run)
      Inferno::Repositories::Results::Model.where(test_run_id: test_run.id).all
        .to_h { |result| [result.test_id || result.test_group_id, result] }
    end

    def current_result(runnable)
      results_repo.current_result_for_test_session(test_session.id, runnable.reference_hash)
    end

    context 'when a group run stopped part way through' do
      let(:cancel_group) { group('demo-easily_cancelled_test') }
      let(:test_run) { run_of(cancel_group) }

      it 'marks the run as done' do
        expect(described_class.end_unfinished_run(test_run.id)).to be(true)
        expect(test_runs_repo.status_for_test_run(test_run.id)).to eq('done')
      end

      it 'gives each unfinished test and the group an error, and keeps the results of finished tests' do
        first, second, third = cancel_group.tests
        record(test_run, first)

        described_class.end_unfinished_run(test_run.id)

        results = results_in(test_run)
        expect(results[first.id].result).to eq('pass')
        [second, third].each do |test|
          expect(results[test.id].values).to include(result: 'error',
                                                     result_message: described_class::UNFINISHED_TEST_MESSAGE)
        end
        expect(results[cancel_group.id].values).to include(result: 'error', result_message: nil)
      end

      it 'hides the results of earlier runs of the unfinished tests' do
        earlier_run = run_of(cancel_group, status: 'done')
        cancel_group.tests.each { |test| record(earlier_run, test) }

        described_class.end_unfinished_run(test_run.id)

        expect(cancel_group.tests.map { |test| current_result(test).result }).to all(eq('error'))
      end
    end

    context 'when a run with nested groups stopped part way through' do
      let(:examples_group) { group('demo-run_as_group_examples') }
      let(:multi_group) { group('demo-run_as_group_examples-run_as_group_multi') }
      let(:finished_group) { multi_group.groups.first }
      let(:unfinished_group) { multi_group.groups.last }
      let(:test_run) { run_of(multi_group) }

      before do
        finished_group.tests.each { |test| record(test_run, test) }
        record(test_run, finished_group)
      end

      it 'keeps the results of finished groups, and gives unfinished groups and their tests an error' do
        described_class.end_unfinished_run(test_run.id)

        results = results_in(test_run)
        expect(results[finished_group.id].result).to eq('pass')
        expect(finished_group.tests.map { |test| results[test.id].result }).to all(eq('pass'))
        expect(results[unfinished_group.id].values)
          .to include(result: 'error', result_message: nil)
        expect(unfinished_group.tests.map { |test| results[test.id].result }).to all(eq('error'))
        expect(results[multi_group.id].result).to eq('error')
      end

      it 'updates the results of the groups above the run' do
        other_group = examples_group.groups.last
        earlier_run = run_of(other_group, status: 'done')
        other_group.tests.each { |test| record(earlier_run, test) }
        record(earlier_run, other_group)

        described_class.end_unfinished_run(test_run.id)

        expect(current_result(examples_group).result).to eq('error')
      end
    end

    context 'when a resumed run stopped before its waiting group finished' do
      let(:cancel_group) { group('demo-easily_cancelled_test') }
      let(:test_run) { run_of(cancel_group, status: 'queued') }

      it 'replaces the waiting results saved before the run was resumed' do
        first, second, = cancel_group.tests
        record(test_run, first)
        record(test_run, second, 'wait')
        record(test_run, cancel_group, 'wait')

        described_class.end_unfinished_run(test_run.id)

        results = results_in(test_run)
        expect(results[second.id].values).to include(result: 'error',
                                                     result_message: described_class::UNFINISHED_TEST_MESSAGE)
        expect(results[cancel_group.id].result).to eq('error')
        expect(current_result(cancel_group).result).to eq('error')
      end
    end

    context "when a run stopped after a group's tests finished, but before the group's result was saved" do
      let(:cancel_group) { group('demo-easily_cancelled_test') }
      let(:test_run) { run_of(cancel_group) }

      it "works out the group's result from its tests" do
        cancel_group.tests.each { |test| record(test_run, test) }

        described_class.end_unfinished_run(test_run.id)

        expect(results_in(test_run)[cancel_group.id].result).to eq('pass')
      end
    end

    context 'when the run\'s runnable no longer exists' do
      let(:test_run) { run_of(group('demo-easily_cancelled_test')) }

      it 'marks the run as done without recording results' do
        Inferno::Repositories::TestRuns::Model.where(id: test_run.id).update(test_group_id: 'removed-group')

        expect(described_class.end_unfinished_run(test_run.id)).to be(true)
        expect(test_runs_repo.status_for_test_run(test_run.id)).to eq('done')
        expect(results_in(test_run)).to be_empty
      end
    end

    context 'when the run is of a group with no tests' do
      let(:empty_group) do
        Inferno::Repositories::TestGroups.new.find('end_unfinished_run_empty_group') ||
          Inferno::Repositories::TestGroups.new.insert(
            Class.new(Inferno::Entities::TestGroup) { id 'end_unfinished_run_empty_group' }
          )
      end
      let(:test_run) { run_of(empty_group) }

      it 'gives the group an omit result, as running it does' do
        described_class.end_unfinished_run(test_run.id)

        expect(results_in(test_run)[empty_group.id].result).to eq('omit')
      end
    end

    context 'when the run has a result for a test that no longer exists' do
      let(:cancel_group) { group('demo-easily_cancelled_test') }
      let(:test_run) { run_of(cancel_group) }

      it 'ignores that result and ends the run' do
        first, = cancel_group.tests
        removed_result = record(test_run, first)
        Inferno::Repositories::Results::Model.where(id: removed_result.id).update(test_id: 'removed-test')

        expect(described_class.end_unfinished_run(test_run.id)).to be(true)
        expect(cancel_group.tests.map { |test| results_in(test_run)[test.id].result }).to all(eq('error'))
      end
    end

    context 'when the run is waiting' do
      let(:test_run) { run_of(group('demo-easily_cancelled_test'), status: 'waiting') }

      it 'leaves the run and records no results' do
        expect(described_class.end_unfinished_run(test_run.id)).to be(false)
        expect(test_runs_repo.status_for_test_run(test_run.id)).to eq('waiting')
        expect(results_in(test_run)).to be_empty
      end
    end

    context 'when the run was updated after idle_before' do
      let(:test_run) { run_of(group('demo-easily_cancelled_test')) }

      it 'leaves the run and records no results' do
        expect(described_class.end_unfinished_run(test_run.id, idle_before: Time.now - 60)).to be(false)
        expect(test_runs_repo.status_for_test_run(test_run.id)).to eq('running')
        expect(results_in(test_run)).to be_empty
      end
    end
  end
end
