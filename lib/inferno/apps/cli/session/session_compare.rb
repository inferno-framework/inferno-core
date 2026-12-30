require 'csv'
require 'cgi'
require 'uri'
require_relative 'session_details'
require_relative 'session_results'

module Inferno
  module CLI
    module Session
      class SessionCompare < SessionResults
        COMMAND_OPTIONS = {
          expected_results_session: {
            aliases: ['-s'],
            type: :string,
            desc: 'Session ID on the same server. The results of this indicated ' \
                  'session will be used as the expected results. When the compared ' \
                  "session's results do not match, comparison details will not be " \
                  'written to file (use the `-f` option).'
          },
          expected_results_file: {
            aliases: ['-f'],
            type: :string,
            desc: 'Path to a file that contains the expected results. When the session ' \
                  'results do not match the expected results in the file, generated ' \
                  'comparison files will be placed in the same directory. The actual results ' \
                  'file written there contains only the fields that can be compared, normalized; ' \
                  'use `inferno session results` for full results. Expected results ' \
                  'files written by execute_script can be compared unless they contain ' \
                  '<NAME.session_id> placeholders, depend on the script\'s normalized_strings, ' \
                  'or lack the fields of comparisons the script turns off; compare those by ' \
                  'running the script.'
          },
          compare_messages: {
            aliases: ['-m'],
            type: :boolean,
            default: false,
            desc: 'Compare messages when comparing results.'
          },
          strict_messages: {
            type: :boolean,
            default: false,
            desc: 'When comparing messages, fail when warning or info messages differ. By default, ' \
                  'results that differ only in warning or info messages pass, though they are ' \
                  'reported as not matched, since these messages often vary between runs (e.g., ' \
                  'with terminology server responses).'
          },
          compare_result_message: {
            aliases: ['-r'],
            type: :boolean,
            default: false,
            desc: 'Compare result_message when comparing results.'
          },
          compare_requests: {
            type: :boolean,
            default: false,
            desc: 'Compare requests (direction, verb, URL, and status) when comparing results. ' \
                  'Normalized strings are applied to the URL.'
          },
          compare_io: {
            type: :boolean,
            default: false,
            desc: 'Compare inputs and outputs (name and value) when comparing results. ' \
                  'Normalized strings are applied to the values.'
          },
          normalized_strings: {
            aliases: ['-n'],
            type: :array,
            desc: 'Literal strings or regexes to normalize away before comparing ' \
                  '(URL-encoded form of literal strings will also be normalized). Applied after ' \
                  'ISO 8601 timestamps are replaced with <TIMESTAMP>, and before the Inferno base URL ' \
                  'and 64-character lowercase hex values are replaced with <INFERNO_BASE_URL> and ' \
                  '<RANDOM_64_CHAR_HEX>.'
          },
          only_different_messages: {
            aliases: ['-d'],
            type: :boolean,
            default: false,
            desc: 'When displaying messages, requests, and inputs/outputs in CSV output, only show ' \
                  'mismatched ones (hide matching ones).'
          }
        }.freeze

        COMPARED_RESULT_FIELDS = %w[test_id test_group_id test_suite_id result result_message].freeze
        # Compared list field => [fields kept for each entry, field that normalization applies to]
        COMPARED_LIST_FIELDS = {
          'inputs' => [%w[name value], 'value'],
          'outputs' => [%w[name value], 'value'],
          'messages' => [%w[type message], 'message'],
          'requests' => [%w[direction verb url status], 'url']
        }.freeze
        # Option enabling each optional comparison => result fields it compares
        OPTIONAL_COMPARISON_FIELDS = {
          compare_result_message: %w[result_message],
          compare_messages: %w[messages],
          compare_requests: %w[requests],
          compare_io: %w[inputs outputs]
        }.freeze

        # Inferno replaces large input and output values with a message containing a link that
        # varies by run (result id, session id, and host), so only the fact that the value was
        # large is compared.
        LARGE_IO_VALUE_PATTERN = /\A(Input|Output) is too large to display/
        LARGE_IO_VALUE_SIGNATURE = '<too large to compare>'.freeze
        IO_LIST_FIELDS = %w[inputs outputs].freeze

        # ISO 8601 date-times, normalized by default (see standard_normalized_strings)
        TIMESTAMP_NORMALIZATION = {
          'pattern' => '/\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}(?:\.\d+)?(?:Z|[+-]\d{2}:?\d{2})/',
          'replacement' => '<TIMESTAMP>'
        }.freeze
        # 64 lowercase hex characters, as generated by SecureRandom.hex(32) (a common convention for
        # wait identifiers), normalized by default (see standard_normalized_strings)
        RANDOM_64_CHAR_HEX_NORMALIZATION = {
          'pattern' => '/(?<![0-9a-f])[0-9a-f]{64}(?![0-9a-f])/',
          'replacement' => '<RANDOM_64_CHAR_HEX>'
        }.freeze
        # Follows the base URL in its normalization patterns so that it only matches a URL to the
        # same server: it doesn't match when the following characters make a longer host, port, or
        # path segment ('http://localhost:4567' within 'http://localhost:45678',
        # 'http://localhost:4567.evil.com', or 'http://localhost/suites.json' for '.../suites'), or
        # add a port ('http://localhost' within 'http://localhost:4567'). A following '/', '?', '#',
        # quote, bracket, whitespace, or punctuation (including a sentence-ending '.' or ':') ends
        # the URL. The cases are listed in session_compare_spec.
        BASE_URL_BOUNDARY = '(?![A-Za-z0-9_~%-]|\.[A-Za-z0-9]|:\d)'.freeze
        # The same for the URL-encoded base URL, where a following '%' usually starts an encoded
        # '/' or '?', and an encoded ':' ('%3A') followed by a digit starts a port.
        ENCODED_BASE_URL_BOUNDARY = '(?![A-Za-z0-9_~-]|\.[A-Za-z0-9]|%3[Aa]\d)'.freeze

        # The given normalized_strings wrapped in the default normalizations: timestamps come first
        # so that the given rules can refer to their placeholder. The base URL and catch-all rules
        # come after so that given rules see the raw text and take precedence, e.g., for canonical
        # URLs that start with the base URL only when run against that Inferno.
        def self.standard_normalized_strings(normalized_strings, inferno_base_url, default_normalizations: true)
          return Array(normalized_strings) unless default_normalizations

          trailing_rules = [RANDOM_64_CHAR_HEX_NORMALIZATION]
          if inferno_base_url.present?
            trailing_rules.unshift({ 'patterns' => inferno_base_url_patterns(inferno_base_url),
                                     'replacement' => '<INFERNO_BASE_URL>' })
          end
          [TIMESTAMP_NORMALIZATION] + Array(normalized_strings) + trailing_rules
        end

        # Regex pattern strings for each form of the base URL, as is and URL-encoded (regex patterns
        # don't get the automatic URL-encoded variant that plain strings do).
        def self.inferno_base_url_patterns(inferno_base_url)
          inferno_base_url_forms(inferno_base_url).flat_map do |form|
            ["/#{Regexp.escape(form)}#{BASE_URL_BOUNDARY}/",
             "/#{encoded_base_url_pattern(form)}#{ENCODED_BASE_URL_BOUNDARY}/"]
          end
        end

        # The URL-encoded form, matching percent-escapes in either case since some encoders (e.g.,
        # .NET's HttpUtility.UrlEncode) write them in lowercase ('%3a%2f%2f').
        def self.encoded_base_url_pattern(form)
          Regexp.escape(CGI.escape(form)).gsub(/%\h\h/) do |escape|
            escape.gsub(/[A-F]/) { |hex| "[#{hex}#{hex.downcase}]" }
          end
        end

        # The base URL both with and without its scheme's default port (e.g., :443 for https), since
        # recorded request URLs may spell out the default port.
        def self.inferno_base_url_forms(inferno_base_url)
          uri = URI.parse(inferno_base_url)
          return [inferno_base_url] unless uri.host.present? && uri.port == uri.default_port

          with_port = "#{uri.scheme}://#{uri.host}:#{uri.port}#{uri.path}"
          [with_port, "#{uri.scheme}://#{uri.host}#{uri.path}"]
        rescue URI::InvalidURIError
          [inferno_base_url]
        end

        # Options for comparing from the command line, with the default normalizations added to the
        # given normalized strings.
        def self.command_options(options)
          options.merge(
            normalized_strings: standard_normalized_strings(options[:normalized_strings],
                                                            Connection.inferno_base_url(options))
          )
        end

        # Reads an expected results file, returning [results, nil], or [nil, error] unless it can be
        # read and holds a JSON array of result objects.
        def self.read_expected_results(file)
          results = JSON.parse(File.read(file))
          return [results, nil] if results.is_a?(Array) && results.all?(Hash)

          [nil, "Expected results file '#{file}' must contain a JSON array of results."]
        rescue JSON::ParserError => e
          [nil, "Expected results file '#{file}' is not valid JSON: #{e.message.lines.first.to_s.strip.truncate(200)}"]
        rescue SystemCallError => e # e.g., a directory or a file without read permission
          [nil, "Expected results file '#{file}' could not be read: #{e.message}."]
        end

        # Reduces results to the fields used in comparison and applies normalized_strings, so that
        # stored results (expected results files and actual results written on a mismatch) only
        # change when compared content changes. omitted_fields are left out, e.g., the fields of
        # comparisons a script turns off, so that values it doesn't compare aren't stored. Results
        # are in the order test_suite (the session's suite details) defines them in, as in the UI,
        # since the order they're returned in can change between runs.
        def self.results_for_storage(results, normalized_strings = [], omitted_fields: [], test_suite: nil)
          normalizer = Normalizer.for(normalized_strings)
          order = definition_order(test_suite)
          results.sort_by { |result| definition_sort_key(result_id(result), order) }.map do |result|
            stored = result.slice(*(COMPARED_RESULT_FIELDS - omitted_fields))
            if stored['result_message'].present?
              stored['result_message'] = normalizer.normalize(stored['result_message'])
            end
            COMPARED_LIST_FIELDS.keys.excluding(omitted_fields).each do |list_field|
              next unless result[list_field].present?

              stored[list_field] = stored_list(list_field, result[list_field], normalizer)
            end
            stored
          end
        end

        # The id a result is matched on in a comparison.
        def self.result_id(result)
          result['test_id'] || result['test_group_id'] || result['test_suite_id']
        end

        # Runnables test_suite doesn't define (e.g., without suite details) follow the others, by id.
        def self.definition_sort_key(id, order)
          [order.fetch(id.to_s, order.size), id.to_s]
        end

        # { runnable id => position } with each runnable before its groups and tests.
        def self.definition_order(runnable, order = {})
          return order unless runnable.is_a?(Hash)

          order[runnable['id']] = order.size if runnable['id'].present?
          runnable['test_groups']&.each { |group| definition_order(group, order) }
          runnable['tests']&.each { |test| definition_order(test, order) }
          order
        end

        # A list is stored in a stable order, since it's compared regardless of the order its entries
        # were recorded in (e.g., concurrent requests), so that the order doesn't change the file.
        def self.stored_list(list_field, entries, normalizer)
          entry_fields, normalized_field = COMPARED_LIST_FIELDS[list_field]
          stored_entries = entries.map do |entry|
            stored_entry = entry.slice(*entry_fields)
            stored_entry[normalized_field] =
              if IO_LIST_FIELDS.include?(list_field)
                stored_io_value(entry[normalized_field], normalizer)
              else
                normalizer.normalize(entry[normalized_field])
              end
            stored_entry.compact
          end
          stored_entries.sort_by { |entry| stored_entry_sort_key(list_field, entry) }
        end

        # Messages are in the order they're compared in (by type, then text), and other entries are
        # ordered by their fields.
        def self.stored_entry_sort_key(list_field, entry)
          if list_field == 'messages'
            [ComparedTestResult::MESSAGE_TYPE_ORDER.fetch(entry['type'].to_s,
                                                          ComparedTestResult::UNKNOWN_MESSAGE_TYPE_ORDER),
             entry['message'].to_s]
          else
            COMPARED_LIST_FIELDS[list_field].first.map { |field| entry[field].to_s }
          end
        end

        # Results in stored form as the contents of a results file, ending with a newline as most
        # editors and tools expect.
        def self.stored_results_json(results, normalized_strings = [], omitted_fields: [], test_suite: nil)
          "#{JSON.pretty_generate(results_for_storage(results, normalized_strings, omitted_fields:, test_suite:))}\n"
        end

        # Inputs and outputs may have non-string or large values (see LARGE_IO_VALUE_PATTERN).
        def self.stored_io_value(value, normalized_strings)
          return if value.nil?

          value = value.to_json unless value.is_a?(String)
          return LARGE_IO_VALUE_SIGNATURE if value.match?(LARGE_IO_VALUE_PATTERN)

          Normalizer.for(normalized_strings).normalize(value)
        end

        # [pattern, replacement] pairs for normalized_strings. Plain strings yield a second pair for
        # their URL-encoded form.
        def self.normalization_pairs(normalized_strings)
          Array(normalized_strings).flat_map do |entry|
            parse_normalize_entry(entry).flat_map do |pattern, replacement|
              patterns = pattern.is_a?(Regexp) ? [pattern] : [pattern, CGI.escape(pattern)]
              patterns.map { |each_pattern| [each_pattern, replacement] }
            end
          end
        end

        # Parses a normalized_strings entry into an array of [pattern, replacement] pairs.
        def self.parse_normalize_entry(entry)
          if entry.is_a?(Hash)
            replacement = entry['replacement'] || '<NORMALIZED>'
            Array(entry['patterns'] || entry['pattern']).map do |pattern|
              [parse_pattern_string(pattern.to_s), replacement]
            end
          else
            [[parse_pattern_string(entry.to_s), '<NORMALIZED>']]
          end
        end

        # normalized_strings parsed once into [pattern, replacement] pairs, for applying to many
        # strings (e.g., every message, request, and input/output in a comparison). Entries may be:
        #   - A plain string: literal match, replacement defaults to '<NORMALIZED>'
        #   - A "/pattern/[flags]" string: compiled to Regexp, replacement defaults to '<NORMALIZED>'
        #   - A hash with 'pattern' or 'patterns' and optional 'replacement' keys (from YAML):
        #       pattern: '/code_challenge=[A-Za-z0-9+\/=_-]{20,}/'
        #       replacement: '<CODE_CHALLENGE>'
        #     Or multiple patterns sharing one replacement:
        #       patterns:
        #         - '/code_challenge=[A-Za-z0-9+\/=_-]{20,}/'
        #         - '/code_verifier=[A-Za-z0-9+\/=_-]{20,}/'
        #       replacement: '<PKCE_VALUE>'
        # The URL-encoded form of plain strings is also replaced.
        class Normalizer
          def self.for(normalized_strings)
            normalized_strings.is_a?(Normalizer) ? normalized_strings : new(normalized_strings)
          end

          def initialize(normalized_strings)
            @pairs = SessionCompare.normalization_pairs(normalized_strings).freeze
          end

          def normalize(str)
            return str unless str.present?

            @pairs.reduce(str) { |normalized, (pattern, replacement)| normalized.gsub(pattern, replacement) }
          end
        end

        def self.parse_pattern_string(str)
          return str unless (parsed_regex = str.match(%r{\A/(.+)/([imx]*)\z}m))

          flags = 0
          flags |= Regexp::IGNORECASE if parsed_regex[2].include?('i')
          flags |= Regexp::MULTILINE  if parsed_regex[2].include?('m')
          flags |= Regexp::EXTENDED   if parsed_regex[2].include?('x')
          Regexp.new(parsed_regex[1], flags)
        end

        def run
          display_compared_results
          if output_directory.present? && !results_match?
            save_actual_results_to_file
            comparison_csv_file = save_comparison_csv_to_file
          end
          warn tolerated_differences_summary(comparison_csv_file) if !results_match? && results_pass?

          if results_pass?
            exit(0)
          else
            exit(3)
          end
        end

        # Describes a comparison that passes although some warning or info messages differ.
        def tolerated_differences_summary(comparison_csv_file = nil)
          count = compared_results.sum(&:tolerated_message_difference_count)
          summary = "Passed despite #{count} warning/info message #{'difference'.pluralize(count)} " \
                    '(use --strict-messages to fail on these)'
          comparison_csv_file ? "#{summary}; see #{comparison_csv_file}" : summary
        end

        def results_timestamp
          @results_timestamp ||= Time.now.strftime('%Y%m%d_%H%M%S')
        end

        # Output directory is the dirname of the expected results file (-f).
        # Returns nil when -f is not provided (e.g. session-to-session comparison),
        # in which case no output files are written on mismatch.
        def output_directory
          options[:expected_results_file].present? && File.dirname(options[:expected_results_file])
        end

        def output_file_prefix
          return '' unless options[:expected_results_file].present?

          basename = File.basename(options[:expected_results_file])
          basename.end_with?('expected.json') ? basename.sub(/expected\.json$/, '') : ''
        end

        def save_actual_results_to_file
          actual_results_file_name = "#{output_file_prefix}actual_results_#{results_timestamp}#{host_suffix}.json"
          File.write(File.join(output_directory, actual_results_file_name),
                     self.class.stored_results_json(session_results, options[:normalized_strings],
                                                    omitted_fields: Array(options[:omitted_fields]),
                                                    test_suite: session_details['test_suite']))
        end

        # Returns the path of the written file.
        def save_comparison_csv_to_file
          compared_csv_file_name = "#{output_file_prefix}compared_results_#{results_timestamp}#{host_suffix}.csv"
          File.join(output_directory, compared_csv_file_name).tap do |path|
            File.write(path, compared_results_as_csv)
          end
        end

        # Filesystem-safe "_<host>" (plus non-default port, if any) suffix derived from
        # the --inferno-base-url (-I) option, so output filenames can be disambiguated
        # by target server. Empty when -I was not passed or the URL has no host.
        def host_suffix
          inferno_host_slug ? "_#{inferno_host_slug}" : ''
        end

        def inferno_host_slug
          return nil unless options[:inferno_base_url].present?

          uri = begin
            URI.parse(options[:inferno_base_url])
          rescue URI::InvalidURIError
            nil
          end
          host = uri&.host
          return nil unless host

          slug = host.dup
          slug << "_#{uri.port}" if uri.port && uri.port != uri.default_port
          slug.gsub(/[^a-zA-Z0-9.-]/, '_')
        end

        def display_compared_results
          output = {
            matched: results_match?,
            passed: results_pass?,
            results: compared_results.map(&:to_h)
          }
          puts JSON.pretty_generate(output)
        end

        def compared_results_as_csv
          CSV.generate do |csv|
            csv << comparison_csv_header_row
            compared_results.each do |result|
              next unless result.different_result?

              csv << result.comparison_csv_row
            end
          end
        end

        def normalizing?
          options[:normalized_strings].present?
        end

        def comparison_csv_header_row
          normalized_suffix = normalizing? ? ' (normalized)' : ''
          header_row = ['id', 'short_id', 'type', 'different?', 'expected result', 'actual result']
          if options[:compare_result_message]
            header_row << 'result_message different?'
            header_row << "expected result_message#{normalized_suffix}"
            header_row << "actual result_message#{normalized_suffix}"
          end
          if options[:compare_messages]
            header_row << 'messages different?'
            header_row << "expected messages#{normalized_suffix}"
            header_row << "actual messages#{normalized_suffix}"
          end
          if options[:compare_requests]
            header_row << 'requests different?'
            header_row << "expected requests#{normalized_suffix}"
            header_row << "actual requests#{normalized_suffix}"
          end
          if options[:compare_io]
            header_row << 'inputs/outputs different?'
            header_row << "expected inputs/outputs#{normalized_suffix}"
            header_row << "actual inputs/outputs#{normalized_suffix}"
          end

          header_row
        end

        def results_match?
          compared_results.all?(&:same_result?)
        end

        # Results pass when they match, or when they differ only in warning or info messages and
        # strict_messages is off.
        def results_pass?
          compared_results.all?(&:passed?)
        end

        def expected_results
          @expected_results ||= if options[:expected_results_session].present?
                                  results_for_session(options[:expected_results_session])
                                elsif options[:expected_results_file].present?
                                  expected_results_from_file
                                else
                                  puts({ errors: 'No expected results provided.' }.to_json)
                                  exit(3)
                                end
        end

        def expected_results_from_file
          results, error = self.class.read_expected_results(options[:expected_results_file])
          return results unless error

          puts({ errors: error }.to_json)
          exit(3)
        end

        def compared_results
          @compared_results ||= match_result_ids(expected_results, session_results)
        end

        def session_details
          @session_details ||= SessionDetails.new(session_id, options).details_for_session
        end

        def short_id_map
          @short_id_map ||= build_short_id_map(session_details['test_suite'])
        end

        def build_short_id_map(runnable, map = {})
          return map unless runnable.is_a?(Hash)

          map[runnable['id']] = runnable['short_id'] if runnable['id'].present?
          runnable['test_groups']&.each { |group| build_short_id_map(group, map) }
          runnable['tests']&.each { |test| build_short_id_map(test, map) }
          map
        end

        def match_result_ids(expected, actual)
          expected_hash = results_hash_by_id(expected)
          actual_hash = results_hash_by_id(actual)

          # Every compared result shares one Normalizer, so the rules are parsed once per comparison
          result_options = options.merge(normalized_strings: Normalizer.for(options[:normalized_strings]))
          compared_results = expected_hash.map do |id, result|
            ComparedTestResult.new(id, result, actual_hash[id], result_options, short_id_map)
          end
          actual_hash.keys.reject { |id| expected_hash.key?(id) }.each do |id|
            compared_results << ComparedTestResult.new(id, nil, actual_hash[id], result_options, short_id_map)
          end

          # Shown in the order the suite defines them in, as stored, rather than the order the
          # results were returned in
          order = self.class.definition_order(session_details['test_suite'])
          compared_results.sort_by { |compared| self.class.definition_sort_key(compared.id, order) }
        end

        def results_hash_by_id(results)
          results.each_with_object({}) do |result, hash|
            hash[self.class.result_id(result)] = result
          end
        end

        class ComparedTestResult
          attr_reader :id, :expected_result, :actual_result, :options, :short_id_map

          def initialize(id, expected_result, actual_result, options, short_id_map = {})
            @id = id
            @expected_result = expected_result
            @actual_result = actual_result
            @options = options
            @short_id_map = short_id_map
            @same = same_results?
            @passed = @same || passes_with_message_differences?
          end

          def short_id
            short_id_map[id]
          end

          def normalize_string(str)
            normalizer.normalize(str)
          end

          def normalizer
            @normalizer ||= Normalizer.for(options[:normalized_strings])
          end

          # Option enabling each optional comparison => method checking that it matches
          OPTIONAL_COMPARISONS = {
            compare_result_message: :same_result_message?,
            compare_messages: :same_messages?,
            compare_requests: :same_requests?,
            compare_io: :same_io?
          }.freeze

          def same_results?
            same_except_messages? && (!options[:compare_messages] || same_messages?)
          end

          # Whether the result and every compared field other than messages match.
          def same_except_messages?
            return false unless type == 'Compared'
            return false unless expected_result['result'] == actual_result['result']

            OPTIONAL_COMPARISONS.except(:compare_messages).all? { |option, check| !options[option] || send(check) }
          end

          # Message types whose differences don't fail a comparison unless strict_messages is set
          TOLERATED_MESSAGE_TYPES = %w[warning info].freeze

          # Whether the only differences are in warning or info messages. A message whose type changed
          # (e.g., from warning to error) leaves an unmatched message of the other type on one side, so
          # it still fails.
          def passes_with_message_differences?
            return false if options[:strict_messages] || !options[:compare_messages]

            same_except_messages? &&
              unmatched_messages.all? { |message| TOLERATED_MESSAGE_TYPES.include?(message['type'].to_s) }
          end

          def unmatched_messages
            message_comparisons.reject { |entry| entry[:match] }.map { |entry| entry[:expected] || entry[:actual] }
          end

          def passed?
            @passed
          end

          # The number of message differences a passing comparison tolerated.
          def tolerated_message_difference_count
            return 0 if same_result? || !passed?

            unmatched_messages.size
          end

          def same_result_message?
            normalize_string(expected_result['result_message']) == normalize_string(actual_result['result_message'])
          end

          # A request is compared by its direction, verb, URL, and response status.
          # Normalized strings are applied to the URL.
          def request_signature(request)
            [
              request['direction'],
              request['verb'].to_s.upcase,
              normalize_string(request['url'].to_s),
              request['status']
            ].join(' ')
          end

          def sorted_request_signatures(result)
            Array(result&.dig('requests')).map { |request| request_signature(request) }.sort
          end

          # Built once for both the comparison and to_h, since building them normalizes every URL
          def request_signatures
            @request_signatures ||= { expected: sorted_request_signatures(expected_result),
                                      actual: sorted_request_signatures(actual_result) }
          end

          # Requests are compared as an unordered collection since concurrent requests
          # may be recorded in a different order between runs.
          def request_comparisons
            @request_comparisons ||= unordered_comparisons(request_signatures[:expected], request_signatures[:actual])
          end

          # An input or output is compared by its name and value, normalized as when stored.
          def io_signature(kind, entry)
            "#{kind} #{entry['name']}: #{SessionCompare.stored_io_value(entry['value'], normalizer)}"
          end

          def sorted_io_signatures(result)
            (Array(result&.dig('inputs')).map { |input| io_signature('input', input) } +
              Array(result&.dig('outputs')).map { |output| io_signature('output', output) }).sort
          end

          # Built once for both the comparison and to_h, since building them normalizes every value
          def io_signatures
            @io_signatures ||= { expected: sorted_io_signatures(expected_result),
                                 actual: sorted_io_signatures(actual_result) }
          end

          # Inputs and outputs are compared as an unordered collection.
          def io_comparisons
            @io_comparisons ||= unordered_comparisons(io_signatures[:expected], io_signatures[:actual])
          end

          def same_io?
            all_present_on_both_sides?(io_comparisons)
          end

          # Returns [{ signature:, expected: bool, actual: bool }] sorted by signature,
          # where an entry is matched when it is present on both sides.
          def unordered_comparisons(expected_signatures, actual_signatures)
            expected_counts = expected_signatures.tally
            actual_counts = actual_signatures.tally
            (expected_counts.keys | actual_counts.keys).sort.flat_map do |signature|
              expected_count = expected_counts.fetch(signature, 0)
              actual_count = actual_counts.fetch(signature, 0)
              Array.new([expected_count, actual_count].max) do |index|
                { signature:, expected: index < expected_count, actual: index < actual_count }
              end
            end
          end

          def all_present_on_both_sides?(comparisons)
            comparisons.all? { |entry| entry[:expected] && entry[:actual] }
          end

          def same_requests?
            all_present_on_both_sides?(request_comparisons)
          end

          def message_comparisons
            @message_comparisons ||= build_message_comparisons
          end

          MESSAGE_TYPE_ORDER = { 'error' => 0, 'warning' => 1, 'info' => 2 }.freeze
          UNKNOWN_MESSAGE_TYPE_ORDER = 99

          # Messages are aligned by their comparison keys (see message_key), computed once per
          # message rather than for each of the O(n*m) comparisons the alignment makes.
          def build_message_comparisons
            expected, expected_keys = sorted_messages_and_keys(expected_result)
            actual, actual_keys = sorted_messages_and_keys(actual_result)
            lcs_backtrack(lcs_matrix(expected_keys, actual_keys), expected, actual, expected_keys, actual_keys)
          end

          def lcs_matrix(expected_keys, actual_keys)
            matrix = Array.new(expected_keys.size + 1) { Array.new(actual_keys.size + 1, 0) }
            (1..expected_keys.size).each do |expected_index|
              (1..actual_keys.size).each do |actual_index|
                matrix[expected_index][actual_index] =
                  if expected_keys[expected_index - 1] == actual_keys[actual_index - 1]
                    matrix[expected_index - 1][actual_index - 1] + 1
                  else
                    [matrix[expected_index - 1][actual_index],
                     matrix[expected_index][actual_index - 1]].max
                  end
              end
            end
            matrix
          end

          def lcs_backtrack(matrix, expected, actual, expected_keys, actual_keys)
            alignment = []
            expected_index = expected.size
            actual_index = actual.size

            while expected_index.positive? || actual_index.positive?
              same = expected_index.positive? && actual_index.positive? &&
                     expected_keys[expected_index - 1] == actual_keys[actual_index - 1]
              step = lcs_backtrack_step(matrix, expected, actual, expected_index, actual_index, same)
              alignment.unshift(step[:entry])
              expected_index = step[:next_expected_index]
              actual_index = step[:next_actual_index]
            end
            alignment
          end

          # Each step returns { entry:, next_expected_index:, next_actual_index: }.
          # entry is { expected: msg_or_nil, actual: msg_or_nil, match: bool }.
          def lcs_backtrack_step(matrix, expected, actual, expected_index, actual_index, same)
            if same
              # Items match: consume both
              entry = { expected: expected[expected_index - 1], actual: actual[actual_index - 1], match: true }
              { entry:, next_expected_index: expected_index - 1, next_actual_index: actual_index - 1 }
            elsif actual_index.positive? &&
                  (expected_index.zero? ||
                   matrix[expected_index][actual_index - 1] >= matrix[expected_index - 1][actual_index])
              # Item in actual is "Additional": consume only actual
              { entry: { expected: nil, actual: actual[actual_index - 1], match: false },
                next_expected_index: expected_index,
                next_actual_index: actual_index - 1 }
            else
              # Item in expected is "Missing": consume only expected
              { entry: { expected: expected[expected_index - 1], actual: nil, match: false },
                next_expected_index: expected_index - 1,
                next_actual_index: actual_index }
            end
          end

          # A result's messages sorted by type and normalized text, and their keys in the same order.
          def sorted_messages_and_keys(result)
            keyed = Array(result&.dig('messages')).map { |message| [message, message_key(message)] }
            keyed.sort_by! do |_message, (type, text)|
              [MESSAGE_TYPE_ORDER.fetch(type.to_s, UNKNOWN_MESSAGE_TYPE_ORDER), text.to_s]
            end
            [keyed.map(&:first), keyed.map(&:last)]
          end

          def same_messages?
            message_comparisons.all? { |entry| entry[:match] }
          end

          # Messages match when their type and normalized text are the same.
          def message_key(message)
            [message['type'], normalize_string(message['message'])]
          end

          def same_result?
            @same
          end

          def different_result?
            !same_result?
          end

          # Whether a compared result differs in what check (e.g., :same_messages?) compares. Results
          # on only one side aren't compared.
          def different?(check)
            type == 'Compared' && !send(check)
          end

          def to_h
            {
              id: id,
              type: type,
              matched: same_result?,
              passed: passed?,
              expected_result: expected_result&.dig('result'),
              actual_result: actual_result&.dig('result')
            }.merge(optional_to_h_fields)
          end

          def optional_to_h_fields
            fields = {}
            # Both sides are shown normalized, since expected results are stored normalized
            if options[:compare_result_message]
              fields[:expected_result_message] = normalize_string(expected_result&.dig('result_message'))
              fields[:actual_result_message] = normalize_string(actual_result&.dig('result_message'))
            end
            if options[:compare_messages]
              fields[:expected_messages] = normalized_messages(expected_result)
              fields[:actual_messages] = normalized_messages(actual_result)
            end
            fields.merge(requests_to_h_fields, io_to_h_fields)
          end

          def normalized_messages(result)
            result&.dig('messages')&.map { |message| message.merge('message' => normalize_string(message['message'])) }
          end

          def requests_to_h_fields
            return {} unless options[:compare_requests]

            {
              expected_requests: expected_result && request_signatures[:expected],
              actual_requests: actual_result && request_signatures[:actual]
            }
          end

          def io_to_h_fields
            return {} unless options[:compare_io]

            {
              expected_io: expected_result && io_signatures[:expected],
              actual_io: actual_result && io_signatures[:actual]
            }
          end

          def comparison_csv_row
            row = [id, short_id, type, different_result?, expected_result&.dig('result'), actual_result&.dig('result')]
            if options[:compare_result_message]
              row << different?(:same_result_message?)
              row << normalize_string(expected_result&.dig('result_message'))
              row << normalize_string(actual_result&.dig('result_message'))
            end
            if options[:compare_messages]
              row << different?(:same_messages?)
              row << format_messages_for_csv(expected_result)
              row << format_messages_for_csv(actual_result)
            end
            row.concat(requests_csv_columns, io_csv_columns)
          end

          def requests_csv_columns
            return [] unless options[:compare_requests]

            [different?(:same_requests?),
             format_unordered_comparisons_for_csv(request_comparisons, :expected),
             format_unordered_comparisons_for_csv(request_comparisons, :actual)]
          end

          def io_csv_columns
            return [] unless options[:compare_io]

            [different?(:same_io?),
             format_unordered_comparisons_for_csv(io_comparisons, :expected),
             format_unordered_comparisons_for_csv(io_comparisons, :actual)]
          end

          def type
            if expected_result.nil?
              'Additional'
            elsif actual_result.nil?
              'Missing'
            else
              'Compared'
            end
          end

          def format_messages_for_csv(results)
            return '' unless results&.dig('messages').present?

            is_expected = results == expected_result
            lines = message_comparisons.filter_map { |entry| message_line_for_csv(entry, is_expected) }
            collapse_message_lines(lines).join("\n")
          end

          def message_line_for_csv(entry, is_expected)
            return if options[:only_different_messages] && entry[:match]

            msg = is_expected ? entry[:expected] : entry[:actual]
            return if msg.nil?

            message_text_for_csv(msg, entry[:match])
          end

          def collapse_message_lines(lines)
            lines.chunk_while { |a, b| a == b }.map do |group|
              group.size > 1 ? "(#{group.size}) #{group.first}" : group.first
            end
          end

          def format_unordered_comparisons_for_csv(comparisons, side)
            lines = comparisons.filter_map do |entry|
              next unless entry[side]

              matches = entry[:expected] && entry[:actual]
              next if options[:only_different_messages] && matches

              "#{matches ? '- ' : '! '}#{single_line_for_csv(entry[:signature])}"
            end
            collapse_message_lines(lines).join("\n")
          end

          def message_text_for_csv(message, matches)
            prefix = matches ? '- ' : '! '
            text = single_line_for_csv(normalize_string(message['message'].to_s))
            "#{prefix}(#{message['type']}) \"#{text}\""
          end

          # Each message, request, or input/output is one line within its CSV cell, so line breaks and
          # tabs in its text are shown escaped. Backslashes are escaped first, so that a literal '\n'
          # in the text ('\\n' in the CSV) looks different from an escaped line break.
          def single_line_for_csv(text)
            text.gsub('\\') { '\\\\' }
              .gsub("\r\n", '\n').gsub("\n", '\n').gsub("\r", '\r').gsub("\t", '\t')
          end
        end
      end
    end
  end
end
