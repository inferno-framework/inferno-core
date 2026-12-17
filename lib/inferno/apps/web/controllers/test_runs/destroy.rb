require_relative 'cancel_test_run'

module Inferno
  module Web
    module Controllers
      module TestRuns
        class Destroy < Controller
          include Import[
                    test_runs_repo: 'inferno.repositories.test_runs',
                    results_repo: 'inferno.repositories.results'
                  ]
          include CancelTestRun

          def handle(req, res)
            test_run = test_runs_repo.find(req.params[:id])

            # If it doesn't exist, already finished, or currently being cancelled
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
