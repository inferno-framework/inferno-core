module Inferno
  module Jobs
    # Finds test runs that will never finish on their own, and finishes them so
    # that their sessions are not blocked. It is called by the web server when a
    # run is looked at: the UI checks an active run's status every half second.
    #
    # An active (queued, running or cancelling) run is abandoned when no job is
    # queued for it and no Sidekiq worker is executing it. This happens when a
    # worker is killed, for example for using too much memory, or when a job is
    # lost from Redis. An abandoned run is ended with an error result that tells
    # the tester to run the tests again.
    #
    # A waiting run whose wait has expired can no longer be resumed, and is
    # cancelled as the cancel button in the UI would.
    class TestRunMonitor
      JOB_CLASSES = ['Inferno::Jobs::ExecuteTestRun', 'Inferno::Jobs::ResumeTestRun'].freeze

      # A run is only checked for a job once it has not been updated for this
      # long. Sidekiq publishes the jobs each worker is executing every 10
      # seconds, and keeps a killed worker's list for 60 seconds, so a job can
      # be absent from both the queue and the workers' lists for a few seconds
      # after it starts, and a killed worker's job remains listed for a minute.
      GRACE_PERIOD_SECONDS = 90

      # A run is checked for a job at most this often, since the UI checks its
      # status every half second.
      CHECK_INTERVAL_SECONDS = 15

      # A waiting run is cancelled this long after its wait expires, so that it
      # is not cancelled while a request that arrived just before the wait
      # expired is resuming it.
      WAIT_EXPIRY_BUFFER_SECONDS = 30

      @last_checked = {}
      @mutex = Mutex.new

      class << self
        # @param test_run [Inferno::Entities::TestRun, nil]
        # @return [Inferno::Entities::TestRun, nil] the run, reloaded if it was
        #   ended or cancelled
        def check(test_run)
          new.check(test_run)
        end

        # Records that a run is being checked for a job.
        #
        # @return [Boolean] false if the run was checked within the last
        #   CHECK_INTERVAL_SECONDS
        def start_check?(test_run_id, now = Time.now)
          @mutex.synchronize do
            @last_checked.delete_if { |_id, checked_at| checked_at < now - CHECK_INTERVAL_SECONDS }
            next false if @last_checked.key?(test_run_id)

            @last_checked[test_run_id] = now
            true
          end
        end

        def reset_checks
          @mutex.synchronize { @last_checked.clear }
        end
      end

      def check(test_run)
        return test_run if test_run.nil?

        changed =
          if test_run.status == 'waiting'
            cancel_expired_wait(test_run)
          elsif possibly_abandoned?(test_run)
            end_abandoned_test_run(test_run)
          end

        changed ? test_runs_repo.find(test_run.id) : test_run
      rescue StandardError => e
        logger.error("Unable to check whether test run #{test_run.id} can still finish: #{e.class}: #{e.message}")
        test_run
      end

      private

      def cancel_expired_wait(test_run)
        expired_before = Time.now - WAIT_EXPIRY_BUFFER_SECONDS
        return false unless test_run.wait_timeout.present? && to_time(test_run.wait_timeout) < expired_before
        return false unless test_runs_repo.cancel_expired_wait(test_run.id, expired_before:)

        logger.info("Test run #{test_run.id} was cancelled because its wait expired")
        Jobs.perform(
          ResumeTestRun,
          test_run.id,
          tags: [
            'source:wait_expired',
            "session:#{test_run.test_session_id}",
            "run:#{test_run.test_suite_id || test_run.test_group_id || test_run.test_id}"
          ]
        )
        true
      end

      # Only runs executed by Sidekiq are checked: with asynchronous jobs turned
      # off, a run's job runs in the request that started it.
      def possibly_abandoned?(test_run)
        async_jobs? &&
          Repositories::TestRuns::ACTIVE_STATUSES.include?(test_run.status) &&
          to_time(test_run.updated_at) < Time.now - GRACE_PERIOD_SECONDS &&
          self.class.start_check?(test_run.id)
      end

      def end_abandoned_test_run(test_run)
        # The run's time is checked again before it is ended, in case a job
        # started it while Redis was being checked.
        idle_before = Time.now - GRACE_PERIOD_SECONDS
        return false if job_queued?(test_run.id) || job_in_progress?(test_run.id)
        return false unless TestRunner.end_unfinished_run(test_run.id, idle_before:)

        logger.error(
          "Test run #{test_run.id} ended: its status was '#{test_run.status}', but no job was queued " \
          'for it and no worker was executing it'
        )
        true
      end

      def job_queued?(test_run_id)
        Sidekiq::Queue.all.any? do |queue|
          queue.any? { |job| test_run_job?(job, test_run_id) }
        end
      end

      def job_in_progress?(test_run_id)
        Sidekiq::WorkSet.new.any? { |_process, _thread, work| test_run_job?(work.job, test_run_id) }
      end

      def test_run_job?(job, test_run_id)
        JOB_CLASSES.include?(job.klass) && job.args.first == test_run_id
      end

      def async_jobs?
        Application['async_jobs']
      end

      def to_time(value)
        value.is_a?(String) ? Time.parse(value) : value
      end

      def test_runs_repo
        @test_runs_repo ||= Repositories::TestRuns.new
      end

      def logger
        Application['logger']
      end
    end
  end
end
