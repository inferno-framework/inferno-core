RSpec.describe Inferno::Repositories::TestRuns do
  let(:repo) { described_class.new }
  let(:test_session) { test_run.test_session }
  let(:test_run) { repo_create(:test_run) }

  describe '#create' do
    let(:test_group_id) { 'BasicTestSuite::AbcGroup' }
    let(:test_run_definition) do
      {
        test_session_id: test_session.id,
        test_group_id:
      }
    end

    context 'with valid params' do
      it 'persists the test run' do
        test_run = repo.create(test_run_definition)

        expect(test_run).to be_a(Inferno::Entities::TestRun)

        test_run_definition.each do |key, value|
          expect(test_run.send(key)).to eq(value)
        end
      end
    end

    context 'when the runnable cannot be found' do
      it 'raises an error' do
        invalid_params = test_run_definition.merge(test_group_id: 'ABC')

        expect { repo.create(invalid_params) }.to raise_error(Sequel::ValidationFailed, /ABC/)
      end
    end

    context 'when the test_session cannot be found' do
      it 'raises an error' do
        invalid_params = test_run_definition.merge(test_session_id: 'ABC')

        expect { repo.create(invalid_params) }.to raise_error(Sequel::ForeignKeyConstraintViolation)
      end
    end
  end

  describe '#find' do
    context 'when the record can be found' do
      it 'returns a TestRun' do
        record = repo.find(test_run.id)
        expect(record).to be_a(Inferno::Entities::TestRun)
        expect(record.id).to eq(test_run.id)
      end
    end

    context 'when the record can not be found' do
      it 'returns nil' do
        record = repo.find(SecureRandom.uuid)

        expect(record).to be_nil
      end
    end
  end

  describe '#results_for_test_run' do
    let!(:result) { repo_create(:result, test_run_id: test_run.id, message_count: 2, request_count: 2) }
    let(:messages) { result.messages }
    let(:requests) { result.requests }

    it 'returns the results for a test run' do
      results = repo.results_for_test_run(test_run.id)

      expect(results.length).to eq(1)
      expect(results.first.id).to eq(result.id)
    end

    it 'includes messages' do
      results = repo.results_for_test_run(test_run.id)

      expect(results.first.messages.length).to eq(messages.length)
    end

    it 'includes requests' do
      results = repo.results_for_test_run(test_run.id)

      expect(results.first.requests.length).to eq(requests.length)
    end
  end

  describe '#mark_as_done_if_unfinished' do
    ['queued', 'running', 'cancelling'].each do |status|
      it "marks a #{status} run as done" do
        repo.update(test_run.id, status:)

        expect(repo.mark_as_done_if_unfinished(test_run.id)).to be(true)
        expect(repo.status_for_test_run(test_run.id)).to eq('done')
      end
    end

    it 'leaves a waiting run waiting' do
      repo.mark_as_waiting(test_run.id, 'abc', 300)

      expect(repo.mark_as_done_if_unfinished(test_run.id)).to be(false)
      expect(repo.status_for_test_run(test_run.id)).to eq('waiting')
    end

    it 'does not change a run that is already done' do
      repo.mark_as_done(test_run.id)

      expect(repo.mark_as_done_if_unfinished(test_run.id)).to be(false)
    end

    it 'does nothing when the run does not exist' do
      expect(repo.mark_as_done_if_unfinished(SecureRandom.uuid)).to be(false)
    end

    context 'with idle_before' do
      it 'marks a run that has not been updated since then as done' do
        repo.update(test_run.id, status: 'running')

        expect(repo.mark_as_done_if_unfinished(test_run.id, idle_before: Time.now + 1)).to be(true)
      end

      it 'leaves a run that was updated since then' do
        repo.update(test_run.id, status: 'running')

        expect(repo.mark_as_done_if_unfinished(test_run.id, idle_before: Time.now - 60)).to be(false)
        expect(repo.status_for_test_run(test_run.id)).to eq('running')
      end
    end
  end

  describe '#cancel_expired_wait' do
    let!(:waiting_result) do
      repo_create(:result, test_run_id: test_run.id, test_session_id: test_session.id,
                           runnable: { test_id: BasicTestSuite::Suite.groups.first.tests.first.id }, result: 'wait')
    end

    before { repo.mark_as_waiting(test_run.id, 'abc', 300) }

    it 'cancels the run and the waiting test when the wait expired before the given time' do
      expect(repo.cancel_expired_wait(test_run.id, expired_before: Time.now + 301)).to be(true)
      expect(repo.status_for_test_run(test_run.id)).to eq('cancelling')

      result = Inferno::Repositories::Results.new.find(waiting_result.id)
      expect(result.result).to eq('cancel')
      expect(result.result_message)
        .to eq('Test run automatically cancelled: timed out while waiting.')
    end

    it 'cancels the run when it has no waiting test' do
      Inferno::Repositories::Results::Model.where(id: waiting_result.id).delete

      expect(repo.cancel_expired_wait(test_run.id, expired_before: Time.now + 301)).to be(true)
      expect(repo.status_for_test_run(test_run.id)).to eq('cancelling')
    end

    it 'leaves a run whose wait has not expired' do
      expect(repo.cancel_expired_wait(test_run.id, expired_before: Time.now)).to be(false)
      expect(repo.status_for_test_run(test_run.id)).to eq('waiting')
      expect(Inferno::Repositories::Results.new.find(waiting_result.id).result).to eq('wait')
    end

    it 'leaves a run that is no longer waiting' do
      repo.mark_as_no_longer_waiting(test_run.id)

      expect(repo.cancel_expired_wait(test_run.id, expired_before: Time.now + 301)).to be(false)
      expect(repo.status_for_test_run(test_run.id)).to eq('queued')
    end
  end

  describe '#start_run' do
    it 'marks a queued run as running' do
      expect(repo.start_run(test_run.id, 'queued')).to be(true)
      expect(repo.status_for_test_run(test_run.id)).to eq('running')
    end

    it 'leaves a cancelling run cancelling' do
      repo.mark_as_cancelling(test_run.id, 'queued')

      expect(repo.start_run(test_run.id, 'cancelling')).to be(true)
      expect(repo.status_for_test_run(test_run.id)).to eq('cancelling')
    end

    it 'leaves a run whose status changed since it was read' do
      repo.mark_as_done(test_run.id)

      expect(repo.start_run(test_run.id, 'queued')).to be(false)
      expect(repo.status_for_test_run(test_run.id)).to eq('done')
    end
  end

  describe '#mark_as_no_longer_waiting' do
    it 'queues a waiting run' do
      repo.mark_as_waiting(test_run.id, 'abc', 300)

      expect(repo.mark_as_no_longer_waiting(test_run.id)).to be(true)

      updated_run = repo.find(test_run.id)
      expect(updated_run.status).to eq('queued')
      expect(updated_run.identifier).to be_nil
      expect(updated_run.wait_timeout).to be_nil
    end

    it 'only queues a waiting run once' do
      repo.mark_as_waiting(test_run.id, 'abc', 300)
      repo.mark_as_no_longer_waiting(test_run.id)

      expect(repo.mark_as_no_longer_waiting(test_run.id)).to be(false)
    end

    it 'leaves a run that is not waiting' do
      repo.update(test_run.id, status: 'running')

      expect(repo.mark_as_no_longer_waiting(test_run.id)).to be(false)
      expect(repo.status_for_test_run(test_run.id)).to eq('running')
    end
  end

  describe '#mark_as_cancelling' do
    it 'marks the run as cancelling when its status is the given one' do
      repo.update(test_run.id, status: 'running')

      expect(repo.mark_as_cancelling(test_run.id, 'running')).to be(true)
      expect(repo.status_for_test_run(test_run.id)).to eq('cancelling')
    end

    it 'leaves a run whose status is not the given one' do
      repo.mark_as_done(test_run.id)

      expect(repo.mark_as_cancelling(test_run.id, 'running')).to be(false)
      expect(repo.status_for_test_run(test_run.id)).to eq('done')
    end

    context 'without a status' do
      before { allow(Inferno::Application['logger']).to receive(:warn) }

      it 'marks the run as cancelling whatever its status, and warns that this is deprecated' do
        repo.mark_as_done(test_run.id)

        repo.mark_as_cancelling(test_run.id)

        expect(repo.status_for_test_run(test_run.id)).to eq('cancelling')
        expect(Inferno::Application['logger']).to have_received(:warn).with(/deprecated/)
      end
    end
  end

  describe '#mark_as_running' do
    before { allow(Inferno::Application['logger']).to receive(:warn) }

    it 'marks the run as running, and warns that it is deprecated' do
      repo.mark_as_running(test_run.id)

      expect(repo.status_for_test_run(test_run.id)).to eq('running')
      expect(Inferno::Application['logger']).to have_received(:warn).with(/deprecated/)
    end
  end

  describe '#active_test_run_for_session?' do
    before { allow(Inferno::Application['logger']).to receive(:warn) }

    it 'is true when the session has a run that is not done, and warns that it is deprecated' do
      expect(repo.active_test_run_for_session?(test_session.id)).to be(true)
      expect(Inferno::Application['logger']).to have_received(:warn).with(/deprecated/)
    end

    it 'is false when all of the session\'s runs are done' do
      repo.mark_as_done(test_run.id)

      expect(repo.active_test_run_for_session?(test_session.id)).to be(false)
    end
  end

  describe '#unfinished_test_runs_for_session' do
    it "returns the session's runs that are not done" do
      done_run = repo_create(:test_run, test_session:)
      repo.mark_as_done(done_run.id)
      repo.mark_as_waiting(test_run.id, 'abc', 300)

      runs = repo.unfinished_test_runs_for_session(test_session.id)

      expect(runs.map(&:id)).to eq([test_run.id])
      expect(runs.first).to be_a(Inferno::Entities::TestRun)
      expect(runs.first.status).to eq('waiting')
    end
  end
end
