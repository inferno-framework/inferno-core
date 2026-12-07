module Inferno
  module Web
    module Controllers
      module TestRuns
        # Shared cancellation logic for controllers that cancel a test run.
        #
        # Including controllers must provide `test_runs_repo` and
        # `results_repo` (e.g. via `Import`).
        module CancelTestRun
          # Statuses for which a cancel request is a no-op.
          NOT_CANCELLABLE_STATUSES = ['done', 'cancelling'].freeze

          def test_run_cancellable?(test_run)
            !test_run.nil? && !NOT_CANCELLABLE_STATUSES.include?(test_run.status)
          end

          # Marks the test run as cancelling. If the run is waiting, the waiting
          # result is cancelled and a ResumeTestRun job is enqueued so that the
          # run can finish.
          def cancel_test_run(test_run)
            test_run_is_waiting = (test_run.status == 'waiting')
            test_runs_repo.mark_as_cancelling(test_run.id)

            return unless test_run_is_waiting

            waiting_result = results_repo.find_waiting_result(test_run_id: test_run.id)
            results_repo.update_result(waiting_result.id, 'cancel', 'Test cancelled by user')
            Jobs.perform(
              Jobs::ResumeTestRun,
              test_run.id,
              tags: [
                'source:delete',
                "session:#{test_run.test_session_id}",
                "run:#{test_run.test_suite_id || test_run.test_group_id || test_run.test_id}",
                "test:#{waiting_result.test_id}"
              ]
            )
          end
        end
      end
    end
  end
end
