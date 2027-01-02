RSpec.describe Inferno::Jobs::ExecuteTestRun do
  # Which runs are started, and how failures are handled, is covered in
  # test_run_failure_handling_spec.rb.

  it 'does not retry, since a retry would replay the whole test run' do
    expect(described_class.get_sidekiq_options['retry']).to be(false)
  end

  it 'runs the test run from the beginning' do
    test_run = repo_create(:test_run, status: 'queued')
    runner = instance_double(Inferno::TestRunner, start: [])
    allow(Inferno::TestRunner).to receive(:new).and_return(runner)

    described_class.new.perform(test_run.id)

    expect(Inferno::TestRunner).to have_received(:new)
      .with(test_session: having_attributes(id: test_run.test_session_id),
            test_run: having_attributes(id: test_run.id),
            resume: false)
    expect(runner).to have_received(:start)
  end

  context 'when the run is cancelling, because a worker shut down while cancelling it' do
    let(:test_session) { repo_create(:test_session, test_suite_id: 'demo') }
    let(:group) { Inferno::Repositories::TestGroups.new.find('demo-easily_cancelled_test') }
    let(:test_run) do
      repo_create(:test_run, runnable: group.reference_hash, test_session_id: test_session.id, status: 'cancelling')
    end
    let!(:passed_result) do
      repo_create(:result, test_run:, test_session:, runnable: group.tests.first.reference_hash, result: 'pass')
    end

    it 'keeps the results its tests already have, and cancels the rest' do
      described_class.new.perform(test_run.id)

      results = Inferno::Repositories::Results::Model.where(test_run_id: test_run.id, test_group_id: nil).all
      expect(results.select { |result| result.test_id == group.tests.first.id }.map(&:id)).to eq([passed_result.id])
      expect(results.reject { |result| result.id == passed_result.id }.map(&:result)).to eq(['cancel', 'cancel'])
      expect(Inferno::Repositories::TestRuns.new.status_for_test_run(test_run.id)).to eq('done')
    end
  end
end
