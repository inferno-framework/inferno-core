module Inferno
  module Jobs
    class ResumeTestRun
      include Sidekiq::Worker
      include TestRunFailureHandling

      # Retrying would rerun the test that was in progress, resending its
      # requests, so surface failures instead.
      sidekiq_options retry: false

      def perform(test_run_id)
        start_test_run(test_run_id) do |test_run|
          test_session = Inferno::Repositories::TestSessions.new.find(test_run.test_session_id)

          TestRunner.new(test_session:, test_run:, resume: true).start
        end
      end
    end
  end
end
