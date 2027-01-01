module Inferno
  module Web
    module Controllers
      module TestRuns
        class Destroy < Controller
          include Import[
                    test_runs_repo: 'inferno.repositories.test_runs',
                    results_repo: 'inferno.repositories.results'
                  ]

          # How many times to try marking the run as cancelling when its status
          # changes while it is being cancelled.
          MAX_CANCEL_ATTEMPTS = 3

          def handle(req, res)
            test_run = mark_as_cancelling(req.params[:id])

            resume_cancelled_run(test_run) if test_run&.status == 'waiting'

            res.status = 204
          rescue StandardError => e
            Application['logger'].error(e.full_message)
            halt 500, { errors: e.message }.to_json
          end

          # A request to a suite endpoint may have already given the waiting
          # test its result, and not yet resumed the run. It can no longer
          # resume a cancelling run, so the run is still resumed here, and the
          # test keeps the result the endpoint gave it.
          def resume_cancelled_run(test_run)
            waiting_result = results_repo.find_waiting_result(test_run_id: test_run.id)
            results_repo.update_result(waiting_result.id, 'cancel', 'Test cancelled by user') if waiting_result
            Jobs.perform(
              Jobs::ResumeTestRun,
              test_run.id,
              tags: [
                'source:delete',
                "session:#{test_run.test_session_id}",
                "run:#{test_run.test_suite_id || test_run.test_group_id || test_run.test_id}",
                ("test:#{waiting_result.test_id}" if waiting_result)
              ].compact
            )
          end

          # The status is only changed if it is still the one that was read, so
          # that a run that finished in the meantime is not set back to
          # cancelling, and a waiting run that was resumed or cancelled in the
          # meantime does not get a second job.
          #
          # @return [Inferno::Entities::TestRun, nil] the run as it was before it
          #   was marked as cancelling, or nil if it does not exist, already
          #   finished, or is already being cancelled
          def mark_as_cancelling(test_run_id)
            MAX_CANCEL_ATTEMPTS.times do
              test_run = test_runs_repo.find(test_run_id)
              return nil if test_run.nil? || ['done', 'cancelling'].include?(test_run.status)
              return test_run if test_runs_repo.mark_as_cancelling(test_run.id, test_run.status)
            end

            halt 409, { error: 'The test run changed while it was being cancelled. Please try again.' }.to_json
          end
        end
      end
    end
  end
end
