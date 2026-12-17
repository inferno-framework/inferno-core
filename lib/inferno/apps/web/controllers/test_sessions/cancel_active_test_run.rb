require_relative '../test_runs/cancel_test_run'

module Inferno
  module Web
    module Controllers
      module TestSessions
        class CancelActiveTestRun < Controller
          include Import[
                    test_runs_repo: 'inferno.repositories.test_runs',
                    results_repo: 'inferno.repositories.results'
                  ]
          include TestRuns::CancelTestRun

          def handle(req, res)
            test_session = repo.find(req.params[:id])
            halt 404 if test_session.nil?

            test_run = test_runs_repo.active_test_run_for_session(test_session.id)

            # If there is no active run, or it is already being cancelled
            halt 204 unless test_run_cancellable?(test_run)

            cancel_test_run(test_run)

            res.status = 204
          rescue StandardError => e
            Application['logger'].error(e.full_message)
            halt 500, { errors: e.message }.to_json
          end
        end
      end
    end
  end
end
