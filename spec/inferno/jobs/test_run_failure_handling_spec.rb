RSpec.describe Inferno::Jobs::TestRunFailureHandling do
  # Created eagerly, so that it is a real repository in the examples that stub
  # TestRuns.new to simulate database failures.
  let!(:test_runs_repo) { Inferno::Repositories::TestRuns.new }
  let!(:test_run) { repo_create(:test_run, status: 'queued') }
  let(:logger) { instance_spy(Logger) }

  def status
    test_runs_repo.status_for_test_run(test_run.id)
  end

  def error_results
    Inferno::Repositories::Results::Model.where(test_run_id: test_run.id, result: 'error').all
  end

  # The error result on the suite that the run ran.
  def run_error_result
    error_results.find { |result| result.test_suite_id == test_run.test_suite_id }
  end

  [Inferno::Jobs::ExecuteTestRun, Inferno::Jobs::ResumeTestRun].each do |job_class|
    describe "#start_test_run in #{job_class.name.demodulize}" do
      let(:job) { job_class.new }
      let(:started_runs) { [] }

      before do
        allow(job).to receive(:inferno_logger).and_return(logger)
        # Real runners, which are also used to record the results of an ended
        # run, but whose runs are not started.
        allow(Inferno::TestRunner).to receive(:new).and_wrap_original do |original, **args|
          original.call(**args).tap do |runner|
            allow(runner).to receive(:start) do
              started_runs << runner.test_run.id
              []
            end
          end
        end
      end

      ['queued', 'cancelling'].each do |startable_status|
        it "runs a #{startable_status} run" do
          test_runs_repo.update(test_run.id, status: startable_status)

          job.perform(test_run.id)

          expect(started_runs).to eq([test_run.id])
        end
      end

      context 'when the run is already running' do
        it 'ends the run with an error result instead of running it again, since its job was requeued' do
          test_runs_repo.update(test_run.id, status: 'running')

          expect(job.perform(test_run.id)).to eq([])
          expect(started_runs).to be_empty
          expect(status).to eq('done')
          expect(run_error_result).to be_present
          job_name = job_class.name.demodulize
          expect(logger).to have_received(:warn)
            .with(/#{test_run.id} was not started again by a requeued #{job_name}.*'running', so it was ended/)
        end
      end

      context 'when the run is already done' do
        it 'does not start it again' do
          test_runs_repo.mark_as_done(test_run.id)

          job.perform(test_run.id)

          expect(started_runs).to be_empty
          expect(error_results).to be_empty
          expect(logger).to have_received(:warn).with(/'done'\z/)
        end
      end

      context 'when the run is waiting' do
        it 'leaves it waiting, so that it can still be resumed' do
          test_runs_repo.mark_as_waiting(test_run.id, 'abc', 300)

          job.perform(test_run.id)

          expect(started_runs).to be_empty
          expect(status).to eq('waiting')
        end
      end

      context 'when the job raises before the run starts' do
        it 'ends the run with an error result and re-raises the error' do
          disconnect = Sequel::DatabaseDisconnectError.new('server closed the connection unexpectedly')
          real_sessions_repo = Inferno::Repositories::TestSessions.new
          sessions_repo = instance_double(Inferno::Repositories::TestSessions)
          allow(Inferno::Repositories::TestSessions).to receive(:new).and_return(sessions_repo)
          # Only the job's own lookup fails: the database is back by the time
          # the run is ended.
          lookups = 0
          allow(sessions_repo).to receive(:find) do |id|
            lookups += 1
            raise disconnect if lookups == 1

            real_sessions_repo.find(id)
          end

          expect { job.perform(test_run.id) }.to raise_error(disconnect)
          expect(status).to eq('done')
          expect(run_error_result).to be_present
          expect(logger).to have_received(:error).with(/Test run #{test_run.id} ended.*DatabaseDisconnectError/)
        end
      end
    end
  end

  describe '#end_test_run_on_failure' do
    let(:job) do
      Class.new do
        include Inferno::Jobs::TestRunFailureHandling
      end.new
    end

    before do
      allow(job).to receive(:inferno_logger).and_return(logger)
      allow(job).to receive(:sleep)
    end

    def run_job_raising(error)
      job.end_test_run_on_failure(test_run.id) { raise error }
    end

    ['queued', 'running', 'cancelling'].each do |active_status|
      it "ends a #{active_status} run with an error result and re-raises the error" do
        test_runs_repo.update(test_run.id, status: active_status)

        expect { run_job_raising(StandardError.new('boom')) }.to raise_error(StandardError, 'boom')
        expect(status).to eq('done')
        expect(run_error_result).to be_present
        expect(error_results.map(&:result_message).compact).to all(eq(Inferno::TestRunner::UNFINISHED_TEST_MESSAGE))
        expect(logger).to have_received(:error).with(/Test run #{test_run.id} ended.*StandardError: boom/)
      end
    end

    context 'when the run is waiting for a request' do
      it 'leaves the run waiting, so that it can still be resumed' do
        test_runs_repo.mark_as_waiting(test_run.id, 'abc', 300)

        expect { run_job_raising(StandardError.new('boom')) }.to raise_error(StandardError, 'boom')
        expect(status).to eq('waiting')
        expect(logger).to_not have_received(:error)
      end
    end

    context 'when Sidekiq stops the job for a worker shutdown' do
      it 'leaves the run unchanged, so that the requeued job can end it' do
        test_runs_repo.update(test_run.id, status: 'running')

        expect { run_job_raising(Sidekiq::Shutdown) }.to raise_error(Sidekiq::Shutdown)
        expect(status).to eq('running')
      end
    end

    context 'when the error was caused by a worker shutdown' do
      it 'leaves the run unchanged and re-raises the error' do
        test_runs_repo.update(test_run.id, status: 'running')
        wrapped = begin
          begin
            raise Sidekiq::Shutdown
          rescue Sidekiq::Shutdown
            raise IOError, 'stream closed'
          end
        rescue IOError
          begin
            raise StandardError, 'request failed'
          rescue StandardError => e
            e
          end
        end

        expect { run_job_raising(wrapped) }.to raise_error(wrapped)
        expect(status).to eq('running')
        expect(logger).to_not have_received(:error)
      end
    end

    context 'when a worker shutdown is deeper in the chain of causes than is checked' do
      it 'treats the error as a failure and ends the run' do
        chained = Sidekiq::Shutdown.new
        (described_class::MAX_CAUSE_DEPTH + 1).times do |depth|
          chained =
            begin
              begin
                raise chained
              rescue StandardError, Sidekiq::Shutdown
                raise StandardError, "wrapper #{depth}"
              end
            rescue StandardError => e
              e
            end
        end

        expect { run_job_raising(chained) }.to raise_error(chained)
        expect(status).to eq('done')
      end
    end

    context 'when the job succeeds' do
      it 'does not change the run' do
        expect(job.end_test_run_on_failure(test_run.id) { [] }).to eq([])
        expect(status).to eq('queued')
      end
    end

    context 'when ending the run fails at first because the database is unavailable' do
      it 'retries until the run is ended' do
        calls = 0
        allow(Inferno::TestRunner).to receive(:end_unfinished_run).and_wrap_original do |original, id|
          calls += 1
          raise Sequel::DatabaseConnectionError, 'the database system is in recovery mode' if calls < 3

          original.call(id)
        end

        expect { run_job_raising(StandardError.new('boom')) }.to raise_error(StandardError, 'boom')
        expect(calls).to eq(3)
        expect(job).to have_received(:sleep).twice
        expect(status).to eq('done')
      end
    end

    context 'when ending the run keeps failing' do
      it 'gives up, logs why, and re-raises the original error' do
        allow(Inferno::TestRunner).to receive(:end_unfinished_run)
          .and_raise(Sequel::DatabaseConnectionError, 'could not connect')

        expect { run_job_raising(StandardError.new('boom')) }.to raise_error(StandardError, 'boom')
        expect(Inferno::TestRunner).to have_received(:end_unfinished_run)
          .exactly(described_class::END_RUN_ATTEMPTS).times
        expect(logger).to have_received(:error)
          .with(/Unable to end test run #{test_run.id}.*5 attempts.*could not connect/)
      end
    end

    context 'when ending the run raises an error that is not a database error' do
      it 'does not retry, logs why, and re-raises the original error' do
        allow(Inferno::TestRunner).to receive(:end_unfinished_run).and_raise(NoMethodError, 'undefined method')

        expect { run_job_raising(StandardError.new('boom')) }.to raise_error(StandardError, 'boom')
        expect(Inferno::TestRunner).to have_received(:end_unfinished_run).once
        expect(logger).to have_received(:error)
          .with(/Unable to end test run #{test_run.id}.*\(1 attempt\): NoMethodError: undefined method/)
      end
    end
  end

  describe '#inferno_logger' do
    it "is the application's logger" do
      job = Class.new { include Inferno::Jobs::TestRunFailureHandling }.new

      expect(job.send(:inferno_logger)).to be(Inferno::Application['logger'])
    end

    it "leaves the job's Sidekiq logger in place" do
      expect(Inferno::Jobs::ExecuteTestRun.new.logger).to be(Sidekiq.logger)
    end
  end
end
