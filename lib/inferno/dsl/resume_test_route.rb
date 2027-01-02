require 'hanami/controller'

module Inferno
  module DSL
    # A base class for creating routes to resume test execution upon receiving
    # an incoming request.
    # @private
    # @see Inferno::DSL::Runnable#resume_test_route
    class ResumeTestRoute < Hanami::Action
      include Import[
                requests_repo: 'inferno.repositories.requests',
                results_repo: 'inferno.repositories.results',
                test_runs_repo: 'inferno.repositories.test_runs',
                tests_repo: 'inferno.repositories.tests'
              ]

      def self.call(...)
        new.call(...)
      end

      # @private
      def test_run_identifier_block
        self.class.singleton_class.instance_variable_get(:@test_run_identifier_block)
      end

      # @private
      def tags
        self.class.singleton_class.instance_variable_get(:@tags)
      end

      # @private
      def result
        self.class.singleton_class.instance_variable_get(:@result)
      end

      # @private
      def find_test_run(test_run_identifier)
        test_runs_repo.find_latest_waiting_by_identifier(test_run_identifier)
      end

      # @private
      def find_waiting_result(test_run)
        results_repo.find_waiting_result(test_run_id: test_run.id)
      end

      # @private
      def update_result(waiting_result, message)
        results_repo.update_result(waiting_result.id, result, message)
      end

      # @private
      def persist_request(request, test_run, waiting_result, test)
        requests_repo.create(
          request.to_hash.merge(
            test_session_id: test_run.test_session_id,
            result_id: waiting_result.id,
            name: test.config.request_name(test.incoming_request_name),
            tags:
          )
        )
      end

      # @private
      def redirect_route(test_run, test)
        "#{Application['base_url']}/test_sessions/#{test_run.test_session_id}##{resume_ui_at_id(test_run, test)}"
      end

      # @private
      def find_test(waiting_result)
        tests_repo.find(waiting_result.test_id)
      end

      # @private
      def resume_ui_at_id(test_run, test)
        test_run.test_suite_id || test_run.test_group_id || test.parent&.id || test.id
      end

      # @private
      def no_test_run_message(test_run_identifier, url)
        base_message = "Inferno could not find an active test run for this request to '#{url}'"

        if test_run_identifier.blank?
          "#{base_message}: no identifier found."
        else
          "#{base_message}: identifier '#{test_run_identifier}' is not associated with a waiting session."
        end
      end

      # @private
      def handle(req, res)
        request = Inferno::Entities::Request.from_hanami_request(req)

        test_run_identifier = instance_exec(request, &test_run_identifier_block)
        result_message = request.query_parameters['message']

        test_run = find_test_run(test_run_identifier)

        halt 500, no_test_run_message(test_run_identifier, request.url) if test_run.nil?

        # Another request, such as a second click on the same link, may have
        # resumed the run since it was found. It is not resumed again.
        unless test_runs_repo.mark_as_no_longer_waiting(test_run.id)
          res.redirect_to "#{Application['base_url']}/test_sessions/#{test_run.test_session_id}"
        end

        waiting_result = find_waiting_result(test_run)

        # A request to a suite endpoint may have already given the waiting
        # test its result, and not yet resumed the run. It can no longer resume
        # the run now that it is queued, so the run is resumed here, and the
        # test keeps the result the endpoint gave it.
        if waiting_result.nil?
          resume_test_run(test_run)
          res.redirect_to "#{Application['base_url']}/test_sessions/#{test_run.test_session_id}"
        end

        test = find_test(waiting_result)

        update_result(waiting_result, result_message)
        persist_request(request, test_run, waiting_result, test)

        resume_test_run(test_run, test)

        res.redirect_to redirect_route(test_run, test)
      end

      # @private
      def resume_test_run(test_run, test = nil)
        Jobs.perform(
          Jobs::ResumeTestRun,
          test_run.id,
          tags: [
            'source:route',
            "session:#{test_run.test_session_id}",
            "run:#{test_run.test_suite_id || test_run.test_group_id || test_run.test_id}",
            ("test:#{test.id}" if test)
          ].compact
        )
      end
    end
  end
end
