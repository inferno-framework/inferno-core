module Inferno
  module Jobs
    class ExecuteTestRun
      include Sidekiq::Worker
      include TestRunFailureHandling

      # Retrying would replay the whole test run, so surface failures instead.
      sidekiq_options retry: false

      def perform(test_run_id)
        start_test_run(test_run_id) do |test_run|
          test_session = Inferno::Repositories::TestSessions.new.find(test_run.test_session_id)

          # A cancelling run is resumed, so that when a worker shut down while
          # cancelling it, and Sidekiq put this job back in the queue, the
          # results its tests already have are kept.
          TestRunner.new(test_session:, test_run:, resume: test_run.status == 'cancelling').start
        end
      end
    end
  end
end
