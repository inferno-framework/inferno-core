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

  describe '#check_for_active_test_run' do
    context 'with an active test' do
      it 'returns true' do
        repo.mark_as_running(test_run.id)

        expect(repo.active_test_run_for_session?(test_session.id)).to be true
      end
    end

    context 'without an active test' do
      it 'returns false' do
        repo.mark_as_done(test_run.id)

        expect(repo.active_test_run_for_session?(test_session.id)).to be false
      end
    end
  end

  describe '#active_test_run_for_session' do
    it 'returns the test run which is not done' do
      repo.mark_as_running(test_run.id)

      expect(repo.active_test_run_for_session(test_session.id)&.id).to eq(test_run.id)
    end

    it 'returns nil when all test runs are done' do
      repo.mark_as_done(test_run.id)

      expect(repo.active_test_run_for_session(test_session.id)).to be_nil
    end

    it 'ignores done test runs that were updated more recently' do
      active_run = repo_create(
        :test_run,
        test_session_id: test_session.id,
        status: 'waiting',
        created_at: 1.minute.ago,
        updated_at: 1.minute.ago
      )
      repo.mark_as_done(test_run.id)

      expect(repo.active_test_run_for_session(test_session.id)&.id).to eq(active_run.id)
    end

    it 'returns nil for a session without test runs' do
      expect(repo.active_test_run_for_session(SecureRandom.uuid)).to be_nil
    end
  end
end
