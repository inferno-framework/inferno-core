require_relative 'validate_runnable_reference'

module Inferno
  module Repositories
    class Results < Repository
      include Import[
                messages_repo: 'inferno.repositories.messages',
                requests_repo: 'inferno.repositories.requests',
                tests_repo: 'inferno.repositories.tests',
                groups_repo: 'inferno.repositories.test_groups',
                suites_repo: 'inferno.repositories.test_suites'
              ]

      def create(params)
        messages = params.delete(:messages) || []
        requests = params.delete(:requests) || []
        super(params).tap do |result|
          messages.each { |message| messages_repo.create(message.merge(result_id: result.id)) }
          requests.each do |request|
            request_id = request.id.presence || requests_repo.create(request.to_hash.merge(result_id: result.id)).id
            add_request(result.id, request_id)
          end
        end
      end

      # Associate an already persisted request with a result so that it is
      # displayed with that result, e.g., an incoming request received while a
      # test is waiting.
      # @private
      def add_request(result_id, request_id)
        result_model = self.class::Model.find(id: result_id)
        request_model = requests_repo.class::Model.find(id: request_id)
        return if result_model.nil? || request_model.nil?

        result_model.add_request(request_model)
      end

      # Get the current result for a particular test/group
      # @private
      # @example
      #   repo.current_result_for_test_session(
      #     test_session_id,
      #     test_id: 'test_id'
      #   )
      def current_result_for_test_session(test_session_id, params)
        update_non_db_entities_ids(params, use_database_id: true)
        self.class::Model
          .where({ test_session_id: }.merge(params))
          .order(Sequel.desc(:updated_at))
          .limit(1)
          .all
          .map! do |result_hash|
            build_entity(
              result_hash
                .to_json_data(json_serializer_options)
                .deep_symbolize_keys!
            )
          end.first
      end

      def build_entity(params)
        runnable =
          if params[:test_id]
            { test: tests_repo.find(params[:test_id]) }
          elsif params[:test_group_id]
            { test_group: groups_repo.find(params[:test_group_id]) }
          elsif params[:test_suite_id]
            { test_suite: suites_repo.find(params[:test_suite_id]) }
          else
            {}
          end
        update_non_db_entities_ids(params)
        entity_class.new(params.merge(runnable))
      end

      def result_for_test_run(params)
        update_non_db_entities_ids(params, use_database_id: true)
        result_hash =
          self.class::Model
            .find(params)
            &.to_hash

        return nil if result_hash.nil?

        build_entity(result_hash)
      end

      def test_run_results_after(test_run_id:, after:)
        Model
          .where(test_run_id:)
          .where { updated_at >= after }
          .to_a
          .map! do |result_hash|
          build_entity(
            result_hash
              .to_json_data(json_serializer_options)
              .deep_symbolize_keys!
          )
        end
      end

      def find_waiting_result(test_run_id:)
        result_hash =
          Model
            .where(test_run_id:, result: 'wait')
            .where { test_id !~ nil }
            .limit(1)
            .to_a
            .first
            &.to_hash

        return nil if result_hash.nil?

        build_entity(result_hash)
      end

      # Get all of the current results for a test session
      def current_results_for_test_session(test_session_id)
        self.class::Model
          .current_results_for_test_session(test_session_id)
          .eager(:messages)
          .eager(requests: proc { |requests| requests.select(*Entities::Request::SUMMARY_FIELDS) })
          .all
          .map! do |result_hash|
            build_entity(
              result_hash
                .to_json_data(json_serializer_options)
                .deep_symbolize_keys!
            )
          end
      end

      # Get the current results for a list of runnables
      def current_results_for_test_session_and_runnables(test_session_id, runnables)
        self.class::Model
          .current_results_for_test_session_and_runnables(test_session_id, runnables)
          .all
          .map! do |result_hash|
            build_entity(
              result_hash
                .to_json_data(json_serializer_options)
                .deep_symbolize_keys!
            )
          end
      end

      # @param test_run_id [String]
      # @return [Set<String>] the ids of the tests, groups and suites that have
      #   a result in the test run
      def runnable_ids_with_results(test_run_id:)
        self.class::Model
          .where(test_run_id:)
          .select_map([:test_id, :test_group_id, :test_suite_id])
          .flatten
          .compact
          .to_set
      end

      def update_result(result_id, result, result_message = nil)
        update(result_id, result:, result_message:)
      end

      def json_serializer_options
        {
          include: {
            messages: {},
            requests: {
              only: Entities::Request::SUMMARY_FIELDS
            }
          }
        }
      end

      class Model < Sequel::Model(db)
        include ValidateRunnableReference

        def self.current_results_sql(with_runnables_filter: false)
          query = <<~SQL.gsub(/\s+/, ' ').freeze
            SELECT * FROM results a
            WHERE test_session_id = :test_session_id
          SQL
          runnables_filter = <<~SQL.gsub(/\s+/, ' ').freeze
            AND (test_id IN :test_ids OR test_group_id IN :test_group_ids OR test_suite_id IN :test_suite_ids)
          SQL
          subquery = <<~SQL.gsub(/\s+/, ' ').freeze
            AND a.id IN  (
              SELECT id
              FROM results b
              WHERE (b.test_session_id = a.test_session_id AND b.test_id = a.test_id) OR
                    (b.test_session_id = a.test_session_id AND b.test_group_id = a.test_group_id) OR
                    (b.test_session_id = a.test_session_id AND b.test_suite_id = a.test_suite_id)
              ORDER BY updated_at DESC
              LIMIT 1
            )
          SQL
          return "#{query} #{runnables_filter} #{subquery}" if with_runnables_filter

          "#{query} #{subquery}"
        end

        one_to_many :messages, class: 'Inferno::Repositories::Messages::Model', key: :result_id
        many_to_many :requests, class: 'Inferno::Repositories::Requests::Model', join_table: :requests_results,
                                left_key: :results_id, right_key: :requests_id
        many_to_one :test_run, class: 'Inferno::Repositories::TestRuns::Model', key: :test_run_id
        many_to_one :test_session, class: 'Inferno::Repositories::TestSessions::Model', key: :test_session_id

        def before_create
          self.id = SecureRandom.uuid
          time = Time.now
          self.created_at ||= time
          self.updated_at ||= time
          super
        end

        def validate
          super
          errors.add(:result, "'#{result}' is not valid") unless Entities::Result::RESULT_OPTIONS.include?(result)
        end

        def self.current_results_for_test_session(test_session_id)
          fetch(current_results_sql, test_session_id:)
        end

        def self.current_results_for_test_session_and_runnables(test_session_id, runnables)
          test_ids = runnables.select { |runnable| runnable < Entities::Test }.map!(&:database_id)
          test_group_ids = runnables.select { |runnable| runnable < Entities::TestGroup }.map!(&:database_id)
          test_suite_ids = runnables.select { |runnable| runnable < Entities::TestSuite }.map!(&:database_id)

          fetch(
            current_results_sql(with_runnables_filter: true),
            test_session_id:,
            test_ids:,
            test_group_ids:,
            test_suite_ids:
          )
        end
      end
    end
  end
end
