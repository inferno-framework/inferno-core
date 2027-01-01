require_relative 'validate_runnable_reference'

module Inferno
  module Repositories
    class TestRuns < Repository
      include Import[results_repo: 'inferno.repositories.results']

      def json_serializer_options
        {
          include: {
            results: results_repo.json_serializer_options
          }
        }
      end

      def build_entity(params)
        super.tap do |test_run|
          test_run&.results&.map! do |result|
            result.is_a?(Entities::Result) ? result : Entities::Result.new(result)
          end
        end
      end

      def results_for_test_run(test_run_id)
        test_run_hash =
          self.class::Model
            .find(id: test_run_id)
            .to_json_data(json_serializer_options)
            .deep_symbolize_keys!

        test_run_hash[:results]
          .map! { |result| results_repo.build_entity(result) }
      end

      def find_latest_waiting_by_identifier(identifier)
        test_run_hash =
          self.class::Model
            .where(status: 'waiting')
            .where(identifier:)
            .where { wait_timeout >= Time.now }
            .order(Sequel.desc(:updated_at))
            .limit(1)
            .to_a
            &.first
            &.to_hash

        return nil if test_run_hash.nil?

        build_entity(test_run_hash)
      end

      def last_test_run(test_session_id)
        test_run_hash =
          self.class::Model
            .where(test_session_id:)
            .order(Sequel.desc(:updated_at))
            .limit(1)
            .to_a
            .map { |record| record.to_json_data.deep_symbolize_keys! }
            &.first
            &.to_hash

        return nil if test_run_hash.nil?

        build_entity(test_run_hash)
      end

      def status_for_test_run(id)
        self.class::Model.where(id:).get(:status)
      end

      # Starts a run that a job is about to execute, as long as its status is
      # still the one the job read. A cancelling run stays cancelling, so that
      # its remaining tests are cancelled.
      #
      # @param test_run_id [String]
      # @param status [String] the run's status when the job read it
      # @return [Boolean] whether the run was started
      def start_run(test_run_id, status)
        new_status = status == 'cancelling' ? 'cancelling' : 'running'

        self.class::Model
          .where(id: test_run_id, status:)
          .update(status: new_status, updated_at: Time.now)
          .positive?
      end

      # @deprecated Use {#start_run}, which only starts a run whose status has
      #   not changed since it was read
      def mark_as_running(test_run_id)
        Application['logger'].warn(
          'TestRuns#mark_as_running is deprecated and will be removed in an upcoming release. ' \
          'Use TestRuns#start_run instead.'
        )
        update(test_run_id, status: 'running')
      end

      def mark_as_done(test_run_id)
        update(test_run_id, status: 'done')
      end

      # The statuses of a run that a job is executing or about to execute.
      ACTIVE_STATUSES = ['queued', 'running', 'cancelling'].freeze

      # Marks a run that nothing is going to finish as done. A run that is
      # done or waiting is left alone: a waiting run is not being executed by a
      # job, and can still be resumed or cancelled. Use
      # TestRunner.end_unfinished_run to also record results that tell the
      # tester what happened.
      #
      # @param test_run_id [String]
      # @param idle_before [Time, nil] if given, the run is only marked as done
      #   when it has not been updated since this time
      # @return [Boolean] whether the run was marked as done
      def mark_as_done_if_unfinished(test_run_id, idle_before: nil)
        runs = self.class::Model.where(id: test_run_id, status: ACTIVE_STATUSES)
        runs = runs.where { updated_at < idle_before } if idle_before

        runs.update(status: 'done', updated_at: Time.now).positive?
      end

      # Cancels a waiting run whose wait has expired, as the cancel button in
      # the UI does: the run is marked as cancelling and the waiting test's
      # result becomes 'cancel'. The caller must then start a ResumeTestRun job
      # to cancel the rest of the run's tests and finish it.
      #
      # @param test_run_id [String]
      # @param expired_before [Time] the run is only cancelled if its wait
      #   expired before this time
      # @return [Boolean] whether the run was cancelled
      def cancel_expired_wait(test_run_id, expired_before:)
        self.class::Model.db.transaction do
          runs = self.class::Model
            .where(id: test_run_id, status: 'waiting')
            .where { wait_timeout < expired_before }

          next false unless runs.update(status: 'cancelling', updated_at: Time.now).positive?

          waiting_result = results_repo.find_waiting_result(test_run_id:)
          if waiting_result
            results_repo.update_result(
              waiting_result.id,
              'cancel',
              'Test run automatically cancelled: timed out while waiting.'
            )
          end
          true
        end
      end

      # @deprecated Use {#unfinished_test_runs_for_session}, and
      #   Jobs::TestRunMonitor.check to end runs that will never finish
      def active_test_run_for_session?(test_session_id)
        Application['logger'].warn(
          'TestRuns#active_test_run_for_session? is deprecated and will be removed in an upcoming release. ' \
          'Use TestRuns#unfinished_test_runs_for_session instead.'
        )
        self.class::Model
          .where(test_session_id:)
          .exclude(status: 'done')
          .count.positive?
      end

      # @param test_session_id [String]
      # @return [Array<Inferno::Entities::TestRun>] the session's runs that are not done
      def unfinished_test_runs_for_session(test_session_id)
        self.class::Model
          .where(test_session_id:)
          .exclude(status: 'done')
          .all
          .map { |record| build_entity(record.to_hash) }
      end

      def mark_as_waiting(test_run_id, identifier, timeout)
        update(
          test_run_id,
          status: 'waiting',
          identifier:,
          wait_timeout: Time.now + timeout.seconds
        )
      end

      # Only one request can resume a waiting run, so that a run is not resumed
      # by more than one job.
      #
      # @param test_run_id [String]
      # @return [Boolean] whether the run was waiting, and is now queued
      def mark_as_no_longer_waiting(test_run_id)
        self.class::Model
          .where(id: test_run_id, status: 'waiting')
          .update(status: 'queued', identifier: nil, wait_timeout: nil, updated_at: Time.now)
          .positive?
      end

      # @param test_run_id [String]
      # @param status [String, nil] the run is only marked as cancelling if its
      #   status is still this one. Passing no status is deprecated: the run is
      #   then marked as cancelling whatever its status, and the updated record
      #   is returned.
      # @return [Boolean, Sequel::Model] whether the run was marked as
      #   cancelling, or the updated record when no status is given
      def mark_as_cancelling(test_run_id, status = nil)
        if status.nil?
          Application['logger'].warn(
            'Calling TestRuns#mark_as_cancelling without a status is deprecated and will be removed in an ' \
            "upcoming release. Pass the run's status as it was read."
          )
          return update(test_run_id, status: 'cancelling')
        end

        self.class::Model
          .where(id: test_run_id, status:)
          .update(status: 'cancelling', updated_at: Time.now)
          .positive?
      end

      class Model < Sequel::Model(db)
        include ValidateRunnableReference

        one_to_many :results,
                    eager: [:messages, :requests],
                    class: 'Inferno::Repositories::Results::Model',
                    key: :test_run_id
        many_to_one :test_session, class: 'Inferno::Repositories::TestSessions::Model', key: :test_session_id

        def validate
          super
          if status.present? && !Entities::TestRun::STATUS_OPTIONS.include?(status) # rubocop:disable Style/GuardClause
            errors.add(:status, "'#{status}' is not valid")
          end
        end

        def before_create
          self.id = SecureRandom.uuid
          time = Time.now
          self.created_at ||= time
          self.updated_at ||= time
          super
        end
      end
    end
  end
end
