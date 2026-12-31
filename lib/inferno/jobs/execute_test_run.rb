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

          TestRunner.new(test_session:, test_run:).start
        end
      end
    end
  end
end
