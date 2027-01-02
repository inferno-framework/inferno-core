module Inferno
  module Jobs
    # Keeps a test run job from leaving its run unfinished, or running it twice.
    #
    # Test run jobs are not retried, so once one raises, nothing else will finish
    # its run. Without this, the run would stay queued or running indefinitely,
    # and its session would refuse to start another run. This happens, for
    # example, when the database restarts and the job's connection is dropped.
    # The run is ended with an error result that tells the tester to run the
    # tests again, and the error is then re-raised so that Sidekiq still reports
    # the failure.
    #
    # Sidekiq stops the jobs still running at a worker shutdown by raising
    # Sidekiq::Shutdown in them, and puts the jobs back in the queue. Those runs
    # are not ended when the error is raised, including when Inferno code
    # outside a test has wrapped Sidekiq::Shutdown in an error of its own.
    # Instead, when the requeued job starts, it finds the run already running
    # and ends it rather than running it again (see #start_test_run). If code
    # in a test (such as an HTTP client) wraps Sidekiq::Shutdown in a
    # StandardError, the test is given an error result like any other error,
    # and the run continues until the worker exits. The requeued job then ends
    # the run as above.
    #
    # Runs whose worker was killed, or whose job was lost, are ended by
    # TestRunMonitor.
    module TestRunFailureHandling
      # A run is created as queued, and is queued again when a waiting run is
      # resumed. It may be cancelled before its job starts, and a waiting run is
      # cancelled by setting it to cancelling and starting a job to finish it.
      # A run in any other status when its job starts was already started by an
      # earlier copy of the job.
      STARTABLE_STATUSES = ['queued', 'cancelling'].freeze

      # The error that failed the job may mean that the database is restarting,
      # so ending the run is retried for a short time.
      END_RUN_ATTEMPTS = 5
      END_RUN_RETRY_DELAY_SECONDS = 2

      # How far down an error's chain of causes to look for Sidekiq::Shutdown.
      MAX_CAUSE_DEPTH = 10

      # Yields the run if it can be started, and otherwise ends it. Ends the run
      # if the block raises.
      #
      # @param test_run_id [String]
      # @yieldparam test_run [Inferno::Entities::TestRun]
      def start_test_run(test_run_id)
        end_test_run_on_failure(test_run_id) do
          test_run = Inferno::Repositories::TestRuns.new.find(test_run_id)

          if STARTABLE_STATUSES.include?(test_run.status)
            yield test_run
          else
            end_interrupted_test_run(test_run)
          end
        end
      end

      def end_test_run_on_failure(test_run_id)
        yield
      rescue StandardError => e
        end_failed_test_run(test_run_id, e) unless caused_by_shutdown?(e)
        raise
      end

      private

      # When a worker shuts down while a run is in progress, Sidekiq puts the
      # run's job back in the queue. Starting the run again would repeat its
      # tests without the tester knowing, resending requests to the system under
      # test, and tests that depend on earlier requests (such as a refresh token
      # that is replaced when it is used) could then fail. The interrupted run
      # is ended instead, so that the tester can see that it stopped and run the
      # tests again. A run that is waiting is left alone, because the request it
      # is waiting for can still resume it.
      def end_interrupted_test_run(test_run)
        ended = Inferno::TestRunner.end_unfinished_run(test_run.id)
        inferno_logger.warn(
          "Test run #{test_run.id} was not started again by a requeued #{self.class.name.demodulize} job: " \
          "its status was '#{test_run.status}'#{', so it was ended' if ended}"
        )
        []
      end

      def caused_by_shutdown?(error)
        cause = error.cause
        MAX_CAUSE_DEPTH.times do
          return false if cause.nil?
          return true if cause.is_a?(Sidekiq::Shutdown)

          cause = cause.cause
        end
        false
      end

      def end_failed_test_run(test_run_id, error)
        attempts = 0
        begin
          attempts += 1
          ended = Inferno::TestRunner.end_unfinished_run(test_run_id)
          if ended
            inferno_logger.error(
              "Test run #{test_run_id} ended because its job raised #{error.class}: #{error.message}"
            )
          end
        rescue Sequel::DatabaseError => e
          if attempts < END_RUN_ATTEMPTS
            sleep END_RUN_RETRY_DELAY_SECONDS
            retry
          end
          log_unable_to_end(test_run_id, e, attempts)
        rescue StandardError => e
          log_unable_to_end(test_run_id, e, attempts)
        end
      end

      def log_unable_to_end(test_run_id, error, attempts)
        inferno_logger.error(
          "Unable to end test run #{test_run_id} after its job failed " \
          "(#{attempts} #{attempts == 1 ? 'attempt' : 'attempts'}): #{error.class}: #{error.message}"
        )
      end

      def inferno_logger
        Inferno::Application['logger']
      end
    end
  end
end
