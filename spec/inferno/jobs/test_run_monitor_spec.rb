RSpec.describe Inferno::Jobs::TestRunMonitor do
  let(:monitor) { described_class.new }
  let(:test_runs_repo) { Inferno::Repositories::TestRuns.new }
  let(:test_run) { repo_create(:test_run, status: 'queued') }
  let(:logger) { instance_spy(Logger) }
  let(:queued_jobs) { [] }
  let(:jobs_in_progress) { [] }

  before do
    described_class.reset_checks
    allow(monitor).to receive_messages(logger:, async_jobs?: true)
    allow(Sidekiq::Queue).to receive(:all).and_return([queued_jobs])
    allow(Sidekiq::WorkSet).to receive(:new).and_return(
      jobs_in_progress.map.with_index { |job, index| ['worker:1', "tid#{index}", double(job:)] } # rubocop:disable RSpec/VerifiedDoubles
    )
  end

  def job(test_run_id, klass = 'Inferno::Jobs::ExecuteTestRun')
    instance_double(Sidekiq::JobRecord, klass:, args: [test_run_id])
  end

  def set_run(status:, updated_ago: 0, **values)
    Inferno::Repositories::TestRuns::Model
      .where(id: test_run.id)
      .update(status:, updated_at: Time.now - updated_ago, **values)
    test_runs_repo.find(test_run.id)
  end

  def error_results
    Inferno::Repositories::Results::Model.where(test_run_id: test_run.id, result: 'error').all
  end

  it 'returns nil for no run' do
    expect(monitor.check(nil)).to be_nil
  end

  context 'when an active run has not been updated for the grace period' do
    ['queued', 'running', 'cancelling'].each do |status|
      context "when it is #{status} and no job is queued or in progress for it" do
        it 'ends it with an error result and returns the ended run' do
          run = set_run(status:, updated_ago: 120)

          checked = monitor.check(run)

          expect(checked.status).to eq('done')
          expect(error_results).to_not be_empty
          expect(logger).to have_received(:error)
            .with(/Test run #{test_run.id} ended: its status was '#{status}', but no job was queued/)
        end
      end
    end

    context 'when its job is queued' do
      let(:queued_jobs) { [job('another-run'), job(test_run.id)] }

      it 'leaves it' do
        run = set_run(status: 'queued', updated_ago: 120)

        expect(monitor.check(run).status).to eq('queued')
        expect(error_results).to be_empty
      end
    end

    context 'when the queues were read recently' do
      let(:other_run) { repo_create(:test_run, status: 'queued') }
      let(:queued_jobs) { [job(test_run.id), job(other_run.id)] }

      def make_stale(run)
        Inferno::Repositories::TestRuns::Model.where(id: run.id).update(updated_at: Time.now - 120)
        test_runs_repo.find(run.id)
      end

      it 'does not read them again for a run that was found in them' do
        monitor.check(set_run(status: 'queued', updated_ago: 120))
        described_class.new.tap { |other| allow(other).to receive(:async_jobs?).and_return(true) }
          .check(make_stale(other_run))

        expect(Sidekiq::Queue).to have_received(:all).once
      end

      it 'reads them again for a run that was not found in them' do
        queued_jobs.pop
        monitor.check(set_run(status: 'queued', updated_ago: 120))
        unqueued_run = described_class.new.tap { |other| allow(other).to receive(:async_jobs?).and_return(true) }
          .check(make_stale(other_run))

        expect(Sidekiq::Queue).to have_received(:all).twice
        expect(unqueued_run.status).to eq('done')
      end

      it 'no longer treats a run found in them as queued once the cache has expired' do
        monitor.check(set_run(status: 'queued', updated_ago: 120))

        expect(described_class.recently_queued?(other_run.id)).to be(true)
        expect(described_class.recently_queued?(other_run.id,
                                                Time.now + described_class::QUEUED_RUNS_CACHE_SECONDS + 1))
          .to be(false)
      end
    end

    context 'when only a job of another kind with the same argument is queued' do
      let(:queued_jobs) { [job(test_run.id, 'Inferno::Jobs::InvokeValidatorSession')] }

      it 'ends it' do
        run = set_run(status: 'queued', updated_ago: 120)

        expect(monitor.check(run).status).to eq('done')
      end
    end

    context 'when the run was updated after it was read' do
      it 'leaves it, since a job may have started it' do
        run = set_run(status: 'queued', updated_ago: 120)
        Inferno::Repositories::TestRuns::Model.where(id: test_run.id).update(updated_at: Time.now)

        expect(monitor.check(run)).to eq(run)
        expect(test_runs_repo.status_for_test_run(test_run.id)).to eq('queued')
        expect(logger).to_not have_received(:error)
      end
    end

    context 'when its times are strings' do
      it 'ends it' do
        run = set_run(status: 'running', updated_ago: 120)
        run.updated_at = run.updated_at.iso8601(6)

        expect(monitor.check(run).status).to eq('done')
      end
    end

    context 'when a worker is executing its job' do
      let(:jobs_in_progress) { [job(test_run.id, 'Inferno::Jobs::ResumeTestRun')] }

      it 'leaves it' do
        run = set_run(status: 'running', updated_ago: 120)

        expect(monitor.check(run).status).to eq('running')
      end
    end

    context 'when its job starts while the queues are being read' do
      it 'leaves it' do
        run = set_run(status: 'queued', updated_ago: 120)
        allow(Sidekiq::WorkSet).to receive(:new).and_return(
          [],
          [['worker:1', 'tid', double(job: job(test_run.id))]] # rubocop:disable RSpec/VerifiedDoubles
        )

        expect(monitor.check(run).status).to eq('queued')
        expect(Sidekiq::WorkSet).to have_received(:new).twice
      end
    end

    context 'when only a job of another kind has the same argument' do
      let(:jobs_in_progress) { [job(test_run.id, 'Inferno::Jobs::InvokeValidatorSession')] }

      it 'ends it' do
        run = set_run(status: 'running', updated_ago: 120)

        expect(monitor.check(run).status).to eq('done')
      end
    end

    context 'when it was checked recently' do
      it 'does not check it again until the check interval has passed' do
        run = set_run(status: 'running', updated_ago: 120)
        allow(Sidekiq::WorkSet).to receive(:new).and_return([['worker:1', 'tid', double(job: job(test_run.id))]]) # rubocop:disable RSpec/VerifiedDoubles

        monitor.check(run)
        monitor.check(run)

        expect(Sidekiq::WorkSet).to have_received(:new).once
        expect(described_class.start_check?(test_run.id, Time.now + described_class::CHECK_INTERVAL_SECONDS + 1))
          .to be(true)
      end
    end

    context 'when Redis cannot be reached' do
      it 'leaves the run and logs the problem' do
        run = set_run(status: 'running', updated_ago: 120)
        allow(Sidekiq::Queue).to receive(:all).and_raise(RedisClient::CannotConnectError, 'connection refused')

        expect(monitor.check(run)).to eq(run)
        expect(test_runs_repo.status_for_test_run(test_run.id)).to eq('running')
        expect(logger).to have_received(:error).with(/Unable to check whether test run #{test_run.id}.*refused/)
      end
    end
  end

  context 'when an active run was updated within the grace period' do
    it 'leaves it without checking Redis' do
      run = set_run(status: 'running', updated_ago: 30)

      expect(monitor.check(run).status).to eq('running')
      expect(Sidekiq::Queue).to_not have_received(:all)
    end
  end

  context 'when jobs are not run by Sidekiq' do
    it 'leaves active runs alone' do
      allow(monitor).to receive(:async_jobs?).and_return(false)
      run = set_run(status: 'running', updated_ago: 120)

      expect(monitor.check(run).status).to eq('running')
    end
  end

  context 'when a run is done' do
    it 'leaves it' do
      run = set_run(status: 'done', updated_ago: 120)

      expect(monitor.check(run)).to eq(run)
      expect(Sidekiq::Queue).to_not have_received(:all)
    end
  end

  context 'when a run is waiting' do
    before do
      allow(Inferno::Jobs).to receive(:perform)
      repo_create(:result, test_run:, runnable: { test_id: BasicTestSuite::Suite.groups.first.tests.first.id },
                           result: 'wait')
    end

    context 'when its wait expired more than the buffer ago' do
      it 'cancels it and starts a job to finish it' do
        run = set_run(status: 'waiting', updated_ago: 400, identifier: 'abc',
                      wait_timeout: Time.now - described_class::WAIT_EXPIRY_BUFFER_SECONDS - 5)

        expect(monitor.check(run).status).to eq('cancelling')
        expect(Inferno::Jobs).to have_received(:perform)
          .with(Inferno::Jobs::ResumeTestRun, test_run.id, force_synchronous: false,
                                                           tags: include('source:wait_expired'))
        expect(Inferno::Repositories::Results::Model.where(test_run_id: test_run.id).get(:result)).to eq('cancel')
      end
    end

    context 'when its wait expired more than the buffer ago and it is checked synchronously' do
      it 'cancels it before returning' do
        run = set_run(status: 'waiting', updated_ago: 400, identifier: 'abc',
                      wait_timeout: Time.now - described_class::WAIT_EXPIRY_BUFFER_SECONDS - 5)

        monitor.check(run, synchronous: true)

        expect(Inferno::Jobs).to have_received(:perform)
          .with(Inferno::Jobs::ResumeTestRun, test_run.id, force_synchronous: true, tags: anything)
      end
    end

    context 'when its wait expired, but it was resumed after it was read' do
      it 'leaves it and starts no job' do
        run = set_run(status: 'waiting', updated_ago: 400, identifier: 'abc',
                      wait_timeout: Time.now - described_class::WAIT_EXPIRY_BUFFER_SECONDS - 5)
        test_runs_repo.mark_as_no_longer_waiting(test_run.id)

        expect(monitor.check(run)).to eq(run)
        expect(test_runs_repo.status_for_test_run(test_run.id)).to eq('queued')
        expect(Inferno::Jobs).to_not have_received(:perform)
      end
    end

    context 'when its wait expired within the buffer' do
      it 'leaves it, in case a request that arrived in time is resuming it' do
        run = set_run(status: 'waiting', identifier: 'abc', wait_timeout: Time.now - 5)

        expect(monitor.check(run).status).to eq('waiting')
        expect(Inferno::Jobs).to_not have_received(:perform)
      end
    end

    context 'when its wait has not expired' do
      it 'leaves it' do
        run = set_run(status: 'waiting', updated_ago: 400, identifier: 'abc', wait_timeout: Time.now + 60)

        expect(monitor.check(run).status).to eq('waiting')
        expect(Inferno::Jobs).to_not have_received(:perform)
      end
    end
  end
end
