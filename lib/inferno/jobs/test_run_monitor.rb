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
      #
      # A run's time only changes when its status does, not while its tests
      # execute, so a run that has executed for longer than this is checked
      # every time, and only the workers' lists protect it (see #job_exists?).
      GRACE_PERIOD_SECONDS = 90

      # A run is checked for a job at most this often, since the UI checks its
      # status every half second.
      CHECK_INTERVAL_SECONDS = 15

      # A waiting run is cancelled this long after its wait expires, so that it
      # is not cancelled while a request that arrived just before the wait
      # expired is resuming it.
      WAIT_EXPIRY_BUFFER_SECONDS = 30

      # Reading the queues means reading every job in them, so the runs found to
      # have a queued job are remembered for this long, and the queues are not
      # read again for those runs. A run that was not found is always looked for
      # again, so that a run is never ended because of an out of date list.
      QUEUED_RUNS_CACHE_SECONDS = 5

      @last_checked = {}
      @queued_test_run_ids = Set.new
      @queued_test_run_ids_read_at = nil
      @mutex = Mutex.new

      class << self
        # @param test_run [Inferno::Entities::TestRun, nil]
        # @param synchronous [Boolean] whether a waiting run whose wait has
        #   expired is cancelled before returning, rather than by a job
        # @return [Inferno::Entities::TestRun, nil] the run, reloaded if it was
        #   ended or cancelled
        def check(test_run, synchronous: false)
          new.check(test_run, synchronous:)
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

        # @return [Boolean] whether the run was found to have a queued job
        #   within the last QUEUED_RUNS_CACHE_SECONDS
        def recently_queued?(test_run_id, now = Time.now)
          @mutex.synchronize do
            @queued_test_run_ids_read_at.present? &&
              @queued_test_run_ids_read_at > now - QUEUED_RUNS_CACHE_SECONDS &&
              @queued_test_run_ids.include?(test_run_id)
          end
        end

        def remember_queued(test_run_ids, now = Time.now)
          @mutex.synchronize do
            @queued_test_run_ids = test_run_ids
            @queued_test_run_ids_read_at = now
          end
        end

        def reset_checks
          @mutex.synchronize do
            @last_checked.clear
            @queued_test_run_ids = Set.new
            @queued_test_run_ids_read_at = nil
          end
        end
      end

      def check(test_run, synchronous: false)
        return test_run if test_run.nil?

        changed =
          if test_run.status == 'waiting'
            cancel_expired_wait(test_run, synchronous:)
          elsif possibly_abandoned?(test_run)
            end_abandoned_test_run(test_run)
          end

        changed ? test_runs_repo.find(test_run.id) : test_run
      rescue StandardError => e
        logger.error("Unable to check whether test run #{test_run.id} can still finish: #{e.class}: #{e.message}")
        test_run
      end

      private

      def cancel_expired_wait(test_run, synchronous:)
        expired_before = Time.now - WAIT_EXPIRY_BUFFER_SECONDS
        return false unless test_run.wait_timeout.present? && to_time(test_run.wait_timeout) < expired_before
        return false unless test_runs_repo.cancel_expired_wait(test_run.id, expired_before:)

        logger.info("Test run #{test_run.id} was cancelled because its wait expired")
        Jobs.perform(
          ResumeTestRun,
          test_run.id,
          force_synchronous: synchronous,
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
        return false if job_exists?(test_run.id)
        return false unless TestRunner.end_unfinished_run(test_run.id, idle_before:)

        logger.error(
          "Test run #{test_run.id} ended: its status was '#{test_run.status}', but no job was queued " \
          'for it and no worker was executing it'
        )
        true
      end

      # A job moves from a queue to a worker when it starts. The workers are
      # checked first because that is cheap, and checked again after the queues
      # in case the job started while the queues were being read.
      #
      # A worker only publishes the jobs it took up to 10 seconds later, so a
      # queued run's job that starts after its queue was read can still be
      # missed. The run is then only kept if the job's TestRunner#claim_run
      # commits before the run is ended, a few milliseconds after the job
      # starts. Otherwise the run is ended, and the job finds it done and
      # returns without running it. This needs a run queued for longer than
      # GRACE_PERIOD_SECONDS and a check in those few milliseconds.
      #
      # For a run that is executing, the workers' lists are the only protection
      # against ending it. Each worker rewrites its list every 10 seconds, and
      # the list expires after 60, so an executing job is only missed after its
      # worker has not published its list for a minute: for example when Redis
      # was down for longer than that, or the worker was frozen, and the run is
      # checked before the worker publishes its list again. The run is then
      # ended while its job is still executing it. The job does not check for
      # this, so it keeps executing the run's tests and saving their results,
      # and a later wait in the run sets it back to waiting. If this turns out
      # to happen in practice, jobs could update their run's time while they
      # execute, and stop when they find their run ended.
      def job_exists?(test_run_id)
        job_in_progress?(test_run_id) || job_queued?(test_run_id) || job_in_progress?(test_run_id)
      end

      def job_queued?(test_run_id)
        return true if self.class.recently_queued?(test_run_id)

        queued_test_run_ids =
          Sidekiq::Queue.all.each_with_object(Set.new) do |queue, ids|
            queue.each { |job| ids << job.args.first if JOB_CLASSES.include?(job.klass) }
          end
        self.class.remember_queued(queued_test_run_ids)

        queued_test_run_ids.include?(test_run_id)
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
