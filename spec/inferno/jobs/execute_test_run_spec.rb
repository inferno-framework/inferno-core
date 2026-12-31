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
      .with(test_session: having_attributes(id: test_run.test_session_id), test_run: having_attributes(id: test_run.id))
    expect(runner).to have_received(:start)
  end
end
