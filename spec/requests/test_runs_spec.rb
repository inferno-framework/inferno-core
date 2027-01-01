require 'request_helper'
require_relative '../../lib/inferno/apps/web/router'

RSpec.describe '/test_runs' do
  let(:router) { Inferno::Web::Router }
  let(:response_fields) { ['id', 'inputs', 'results', 'status', 'test_group_id'] }
  let(:test_suite) { BasicTestSuite::Suite }
  let(:test_group_id) { test_suite.groups.first.id }
  let(:test_session) { test_run.test_session }
  let(:test_run) { repo_create(:test_run, runnable: { test_group_id: }) }

  # Runs are only checked for a job when Sidekiq runs them, which it does not in
  # the tests. Sidekiq is treated as running, with no jobs queued or in progress.
  def treat_jobs_as_run_by_sidekiq_with_no_jobs
    Inferno::Jobs::TestRunMonitor.reset_checks
    allow(Inferno::Jobs::TestRunMonitor).to receive(:new).and_wrap_original do |original|
      original.call.tap { |monitor| allow(monitor).to receive(:async_jobs?).and_return(true) }
    end
    allow(Sidekiq::Queue).to receive(:all).and_return([])
    allow(Sidekiq::WorkSet).to receive(:new).and_return([])
  end

  def make_abandoned(test_run)
    Inferno::Repositories::TestRuns::Model
      .where(id: test_run.id)
      .update(status: 'running', updated_at: Time.now - Inferno::Jobs::TestRunMonitor::GRACE_PERIOD_SECONDS - 10)
  end

  describe 'create' do
    let(:create_path) { router.path(:api_test_runs_create) }
    let(:test_run_definition) do
      {
        test_session_id: test_session.id,
        test_group_id:
      }
    end

    context 'with valid input' do
      let(:inputs) do
        [
          { name: 'input1', value: 'value1', type: 'text' },
          { name: 'input2', value: 'value2', type: 'textarea' }
        ]
      end

      it 'renders the test_run json' do
        Inferno::Repositories::TestRuns.new.mark_as_done(test_run.id)
        post_json create_path, test_run_definition.merge(inputs:)

        expect(last_response.status).to eq(200)

        expect(parsed_body).to include(*response_fields)
        expect(parsed_body['id']).to be_present
        expect(parsed_body['test_session_id']).to eq(test_session.id)
      end

      it 'persists inputs to the session data table' do
        Inferno::Repositories::TestRuns.new.mark_as_done(test_run.id)
        session_data_repo = Inferno::Repositories::SessionData.new
        test_run_params = test_run_definition.merge(inputs:)

        post_json create_path, test_run_params

        expect(session_data_repo.db.count).to eq(2)

        inputs.each do |input|
          value = session_data_repo.load(test_session_id: test_session.id, name: input[:name])
          expect(value).to eq(input[:value])
        end
      end

      it 'enqueues an ExecuteTestRun job tagged with the session and run' do
        Inferno::Repositories::TestRuns.new.mark_as_done(test_run.id)
        allow(Inferno::Jobs).to receive(:perform)

        post_json create_path, test_run_definition.merge(inputs:)

        expect(Inferno::Jobs).to have_received(:perform).with(
          Inferno::Jobs::ExecuteTestRun,
          an_instance_of(String),
          tags: contain_exactly("session:#{test_session.id}", "run:#{test_group_id}")
        )
      end
    end

    context 'with a test_run currently in progress' do
      it 'returns a 409 error' do
        post_json create_path, test_run_definition

        expect(last_response.status).to eq(409)
      end
    end

    context 'with a test run in progress that nothing is executing' do
      it 'ends that run and starts the new one' do
        treat_jobs_as_run_by_sidekiq_with_no_jobs
        allow(Inferno::Jobs).to receive(:perform)
        make_abandoned(test_run)
        inputs = [
          { name: 'input1', value: 'value1', type: 'text' },
          { name: 'input2', value: 'value2', type: 'textarea' }
        ]

        post_json create_path, test_run_definition.merge(inputs:)

        expect(last_response.status).to eq(200)
        expect(Inferno::Repositories::TestRuns.new.status_for_test_run(test_run.id)).to eq('done')
        expect(Inferno::Jobs).to have_received(:perform)
          .with(Inferno::Jobs::ExecuteTestRun, parsed_body['id'], tags: anything)
      end
    end

    context 'with the wait_group in progress' do
      let(:runner) { Inferno::TestRunner.new(test_session: wait_test_session, test_run: wait_test_run) }
      let(:wait_test_session) { repo_create(:test_session, test_suite_id: 'demo') }
      let(:wait_test_run) do
        repo_create(:test_run, runnable: { test_group_id: wait_group.id }, test_session_id: wait_test_session.id)
      end
      let(:wait_group) do
        Inferno::Repositories::TestSuites.new.find('demo').groups.find do |group|
          group.id == 'demo-wait_group'
        end
      end

      it 'returns a 409 error' do
        runner.run(wait_group)
        post_json create_path, test_run_definition

        expect(last_response.status).to eq(409)
      end
    end

    context 'with a waiting test run whose wait has expired' do
      let(:test_run) do
        repo_create(:test_run, runnable: { test_group_id: }, status: 'waiting', identifier: 'abc',
                               wait_timeout: Time.now - Inferno::Jobs::TestRunMonitor::WAIT_EXPIRY_BUFFER_SECONDS - 5)
      end

      before do
        repo_create(:result, test_run_id: test_run.id, test_id: test_suite.groups.first.tests.first.id,
                             test_suite_id: nil, test_group_id: nil, result: 'wait')
      end

      it 'cancels that run before starting the new one, rather than leaving it to a job' do
        allow(Inferno::Jobs).to receive(:perform).and_call_original
        inputs = [
          { name: 'input1', value: 'value1', type: 'text' },
          { name: 'input2', value: 'value2', type: 'textarea' }
        ]

        post_json create_path, test_run_definition.merge(inputs:)

        expect(last_response.status).to eq(200)
        expect(Inferno::Jobs).to have_received(:perform)
          .with(Inferno::Jobs::ResumeTestRun, test_run.id, force_synchronous: true, tags: anything)
        expect(Inferno::Repositories::TestRuns.new.status_for_test_run(test_run.id)).to eq('done')
      end
    end

    context 'with a runnable that is marked as not user runnable' do
      let(:run_as_group_group_test_run_definition) do
        {
          test_session_id: run_as_group_test_session.id,
          test_group_id: run_as_group_group.id
        }
      end
      let(:run_as_group_test_test_run_definition) do
        {
          test_session_id: run_as_group_test_session.id,
          test_id: run_as_group_test.id
        }
      end
      let(:run_as_group_test_session) { repo_create(:test_session, test_suite_id: 'demo') }
      let(:run_as_group_test) { run_as_group_group.tests.first }
      let(:run_as_group_group) do
        Inferno::Repositories::TestGroups.new.find('demo-run_as_group_examples').groups.first.groups.first
      end

      it 'returns a 422 error for an unrunnable group' do
        post_json create_path, run_as_group_group_test_run_definition

        expect(last_response.status).to eq(422)
      end

      it 'returns a 422 error for an unrunnable test' do
        post_json create_path, run_as_group_test_test_run_definition

        expect(last_response.status).to eq(422)
      end
    end

    context 'with missing required inputs' do
      let(:inputs) do
        [
          { name: 'input1', value: 'value1', type: 'text' }
        ]
      end

      it 'returns a 422 error when inputs are missing' do
        Inferno::Repositories::TestRuns.new.mark_as_done(test_run.id)
        post_json create_path, test_run_definition.merge(inputs:)

        expect(last_response.status).to eq(422)
      end
    end
  end

  describe 'show' do
    it 'renders the test_run json' do
      get router.path(:api_test_runs_show, id: test_run.id)

      expect(last_response.status).to eq(200)

      expect(parsed_body).to include(*response_fields)
      expect(parsed_body['id']).to eq(test_run.id)
    end

    context 'when nothing is executing the run' do
      it 'ends the run and includes the error results that explain why' do
        treat_jobs_as_run_by_sidekiq_with_no_jobs
        make_abandoned(test_run)

        get router.path(:api_test_runs_show, id: test_run.id), include_results: 'true'

        expect(last_response.status).to eq(200)
        expect(parsed_body['status']).to eq('done')
        runnable_keys = ['test_id', 'test_group_id', 'test_suite_id', 'result_message']
        expect(parsed_body['results'].map { |result| result.slice(*runnable_keys) })
          .to contain_exactly(
            { 'test_id' => test_suite.groups.first.tests.first.id,
              'result_message' => Inferno::TestRunner::UNFINISHED_TEST_MESSAGE },
            { 'test_group_id' => test_group_id },
            # The suite's result is updated from its only group's result.
            { 'test_suite_id' => test_suite.id }
          )
        expect(parsed_body['results'].pluck('result')).to all(eq('error'))
      end
    end
  end

  describe 'destroy' do
    it 'returns 204 when deleted' do
      delete router.path(:api_test_runs_destroy, id: test_run.id)

      expect(last_response.status).to eq(204)
    end

    it 'marks the test run as cancelling' do
      delete router.path(:api_test_runs_destroy, id: test_run.id)

      updated_run = Inferno::Repositories::TestRuns.new.find(test_run.id)

      expect(updated_run.status).to eq('cancelling')
    end

    it 'does not enqueue a job when the test run is not waiting' do
      allow(Inferno::Jobs).to receive(:perform)

      delete router.path(:api_test_runs_destroy, id: test_run.id)

      expect(Inferno::Jobs).to_not have_received(:perform)
    end

    it 'leaves a test run that is done' do
      Inferno::Repositories::TestRuns.new.mark_as_done(test_run.id)

      delete router.path(:api_test_runs_destroy, id: test_run.id)

      expect(last_response.status).to eq(204)
      expect(Inferno::Repositories::TestRuns.new.status_for_test_run(test_run.id)).to eq('done')
    end

    context 'when the test run starts waiting while it is being cancelled' do
      it 'cancels it from its new status' do
        allow(Inferno::Jobs).to receive(:perform)
        waiting_test_id = test_suite.groups.first.tests.first.id
        attempts = 0
        allow_any_instance_of(Inferno::Repositories::TestRuns)
          .to receive(:mark_as_cancelling).and_wrap_original do |original, *args|
            attempts += 1
            if attempts == 1
              Inferno::Repositories::TestRuns.new.mark_as_waiting(test_run.id, 'abc', 300)
              repo_create(:result, test_run_id: test_run.id, test_id: waiting_test_id, test_suite_id: nil,
                                   test_group_id: nil, result: 'wait')
            end
            original.call(*args)
          end

        delete router.path(:api_test_runs_destroy, id: test_run.id)

        expect(last_response.status).to eq(204)
        expect(attempts).to eq(2)
        expect(Inferno::Repositories::TestRuns.new.status_for_test_run(test_run.id)).to eq('cancelling')
        expect(Inferno::Jobs).to have_received(:perform).with(Inferno::Jobs::ResumeTestRun, test_run.id, tags: anything)
      end
    end

    context 'when the test run keeps changing while it is being cancelled' do
      it 'gives up and returns a 409 error' do
        allow_any_instance_of(Inferno::Repositories::TestRuns).to receive(:mark_as_cancelling).and_return(false)

        delete router.path(:api_test_runs_destroy, id: test_run.id)

        expect(last_response.status).to eq(409)
        expect(parsed_body['error']).to match(/changed while it was being cancelled/)
      end
    end

    context 'when the test run is waiting' do
      let(:test_run) do
        repo_create(:test_run, runnable: { test_group_id: }, status: 'waiting', wait_timeout: Time.now + 5.minutes)
      end
      let!(:waiting_result) do
        repo_create(
          :result,
          test_run_id: test_run.id,
          test_id: test_suite.groups.first.tests.first.id,
          test_suite_id: nil,
          test_group_id: nil,
          result: 'wait'
        )
      end

      it 'enqueues a ResumeTestRun job tagged with the source, session, run, and test' do
        allow(Inferno::Jobs).to receive(:perform)

        delete router.path(:api_test_runs_destroy, id: test_run.id)

        expect(Inferno::Jobs).to have_received(:perform).with(
          Inferno::Jobs::ResumeTestRun,
          test_run.id,
          tags: contain_exactly(
            'source:delete',
            "session:#{test_session.id}",
            "run:#{test_group_id}",
            "test:#{waiting_result.test_id}"
          )
        )
      end

      it 'marks the test run as cancelling before the resume job runs' do
        # Stub the resume job so we can observe the state destroy.rb itself
        # writes, rather than the end state after TestRunner's synchronous
        # (in test) cascade completes the run.
        allow(Inferno::Jobs).to receive(:perform)

        delete router.path(:api_test_runs_destroy, id: test_run.id)

        updated_run = Inferno::Repositories::TestRuns.new.find(test_run.id)

        expect(updated_run.status).to eq('cancelling')
      end

      it 'marks the waiting result as cancelled' do
        delete router.path(:api_test_runs_destroy, id: test_run.id)

        updated_result = Inferno::Repositories::Results.new.find(waiting_result.id)

        expect(updated_result.result).to eq('cancel')
        expect(updated_result.result_message).to eq('Test cancelled by user')
      end

      context 'when a suite endpoint has already given the waiting test its result' do
        before { Inferno::Repositories::Results.new.update_result(waiting_result.id, 'pass') }

        it 'still resumes the run, and keeps the result' do
          allow(Inferno::Jobs).to receive(:perform)

          delete router.path(:api_test_runs_destroy, id: test_run.id)

          expect(last_response.status).to eq(204)
          expect(Inferno::Repositories::Results.new.find(waiting_result.id).result).to eq('pass')
          expect(Inferno::Jobs).to have_received(:perform).with(
            Inferno::Jobs::ResumeTestRun,
            test_run.id,
            tags: contain_exactly('source:delete', "session:#{test_session.id}", "run:#{test_group_id}")
          )
        end

        it 'finishes the run' do
          delete router.path(:api_test_runs_destroy, id: test_run.id)

          expect(Inferno::Repositories::TestRuns.new.status_for_test_run(test_run.id)).to eq('done')
          expect(Inferno::Repositories::Results.new.find(waiting_result.id).result).to eq('pass')
        end
      end
    end
  end

  describe '/:id/results' do
    let(:result) { repo_create(:result, message_count: 2) }
    let(:messages) { result.messages }

    it 'renders the results json' do
      get router.path(:api_test_runs_results, id: result.test_run_id)

      expect(last_response.status).to eq(200)
      expect(parsed_body).to all(include('id', 'result', 'test_run_id', 'test_session_id', 'messages'))
      expect(parsed_body.first['messages'].length).to eq(messages.length)
    end
  end
end
