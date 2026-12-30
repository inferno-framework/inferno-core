## 1.8.0
* ID-304: step 2 - add message comparison by @karlnaden in https://github.com/inferno-framework/inferno-core/pull/833
  * NOTE: This update changes the format of execution script expected results files and what is compared, so existing expected results files will not match with the default settings until they are regenerated. Run `bundle exec inferno execute_script -u` for each script and review the changes with `git diff` before committing. Expected results files now contain only the compared fields, stored in normalized form: session ids, the Inferno base URL, ISO 8601 timestamps, and 64-character lowercase hex values are replaced with placeholders, along with script-specific normalizations. As a result, regenerating a file only changes it when compared content changes.
  * NOTE: `execute_script` now compares requests (direction, verb, URL, and status) and inputs/outputs (name and value) by default, in addition to result messages and messages. These values may require scripts to add additional normalizations to account for details that vary between runs, such as UUIDs or tokens. These new comparisons can also be disabled within the script configuration file.
  * NOTE: Execution scripts are now validated before they run. Existing scripts with errors may fail until the reported issues are addressed.
  * NOTE: `alternate_expected_files` conditions on the `inferno_base_url` field now check the configured base URL when `-I` (`--inferno-base-url`) isn't provided, as the `{inferno_base_url}` template token does, rather than an empty string. Scripts that selected an alternate file by matching an empty value (e.g., `not_matches: '.+'`) should match the local base URL instead.
  * NOTE: To keep comparing as before, add the following to the script's `comparison_config`. Existing expected results files can still be compared this way, but files written by the script (including with `-u`) use the new format.
    ```yaml
    comparison_config:
      normalize_session_ids: false
      default_normalizations: false
      compare_requests: false
      compare_io: false
    ```
    Don't use `-u` with these settings in place; see [Comparing Against Expected Results Files in the Prior Format](https://inferno-framework.github.io/docs/advanced-test-features/scripting-execution.html#comparing-against-expected-results-files-in-the-prior-format) for how to migrate.
  * NOTE: When messages are compared, results that differ only in warning or info messages (which often vary between runs, e.g., with terminology server responses) now pass by default in both `execute_script` and `session compare`. They are still reported as not matched (`"matched": false` with `"passed": true` in `session compare` output), the actual results and comparison files are still written, and the number of tolerated differences is reported. Use `--strict-messages`, or `strict_messages: true` in a script's `comparison_config`, to fail on these differences.
  * NOTE: Execution scripts are an experimental feature and breaking changes like those here may continue until formal release.

## 1.7.0
* ID-304: Execution script updates by @karlnaden in https://github.com/inferno-framework/inferno-core/pull/832
* ID-320: Validator v1.0.88 Update by @karlnaden in https://github.com/inferno-framework/inferno-core/pull/836
* ID-327: visual inspection badge by @karlnaden in https://github.com/inferno-framework/inferno-core/pull/838

## 1.6.0
* ID-290: wait test request association by @karlnaden in https://github.com/inferno-framework/inferno-core/pull/828
* ID-292: tester interaction badge by @karlnaden in https://github.com/inferno-framework/inferno-core/pull/829
* ID-293: "certification" maturity by @karlnaden in https://github.com/inferno-framework/inferno-core/pull/830

## 1.5.0
* ID-283: standardize must support string output by @karlnaden in https://github.com/inferno-framework/inferno-core/pull/824. 
  * NOTE: This update hardens implicit rules around metadata extracted for the purpose of must support analysis that may cause existing test kits to fail with runtime errors if hand-coded metadata is in use. With metadata YAML files like those used in the us_core_test_kit and many others, entries within the `must_supports.extensions` list must have an `id` field and the entries within the `must_supports.slices` list must have a `slice_id` field with the id of corresponding item within the FHIR StructureDefinition. This requirement was not previously enforced but was always necessary to provide actionable feedback. The requirement is now enforced at runtime.
* ID-276: Rework patternCodeableConcept / patternCoding slice matching by @FlexonyoPizza in https://github.com/inferno-framework/inferno-core/pull/822
* ID-276: Support Required Bindings to ValueSets that include a whole code system by @FlexonyoPizza in https://github.com/inferno-framework/inferno-core/pull/825
  * NOTE: this update can change generated profile metadata for must support checks.
* ID-266: Upgrade roo dependency to version 3.0 by @abhinandan2012 in https://github.com/inferno-framework/inferno-core/pull/826

## 1.4.6
* Code coverage update by @karlnaden in https://github.com/inferno-framework/inferno-core/pull/819
* ID-275: sqlite wait lock fix by @karlnaden in https://github.com/inferno-framework/inferno-core/pull/818

## 1.4.5
* Resolve template errors by @karlnaden in https://github.com/inferno-framework/inferno-core/pull/810
* FQM-470: Add support for patternString slice discriminator by @tstrass in https://github.com/inferno-framework/inferno-core/pull/811
* FQM-477: Filter out elements with max cardinality of 0 in MS metadata extraction by @tstrass in https://github.com/inferno-framework/inferno-core/pull/813
* FQM-476: Allow for disabling of required inputs by @tstrass in https://github.com/inferno-framework/inferno-core/pull/814
* ID-267: enable when chain by @karlnaden in https://github.com/inferno-framework/inferno-core/pull/815

## 1.4.4
* ID-227: General cleanup and minor enhancements by @karlnaden in https://github.com/inferno-framework/inferno-core/pull/809

## 1.4.3
* Add around_test hook so instrumentation can be scoped per test by @KyleOps in https://github.com/inferno-framework/inferno-core/pull/797
* ID-167 suite endpoint error response customization by @karlnaden in https://github.com/inferno-framework/inferno-core/pull/802
* ID-179: Disable Validator Terminology Cache by @karlnaden in https://github.com/inferno-framework/inferno-core/pull/801
* ID-184: recursive must support definitions by @karlnaden in https://github.com/inferno-framework/inferno-core/pull/805
* ID-82: fix suite-level unmatched requirements bug by @karlnaden in https://github.com/inferno-framework/inferno-core/pull/779
* ID-219: support expansion-parameters on validator calls by @karlnaden in https://github.com/inferno-framework/inferno-core/pull/806

## 1.4.2
* ID-178: oj upgrade cleanup and execution scripts and logging improvements by @karlnaden in https://github.com/inferno-framework/inferno-core/pull/799
* Compute children_available_inputs once per available_inputs call by @KyleOps in https://github.com/inferno-framework/inferno-core/pull/803

## 1.4.1
* bump dependencies by @karlnaden in https://github.com/inferno-framework/inferno-core/pull/800

## 1.4.0
* Container configuration updates as per recommendations by @arunkumarhk in https://github.com/inferno-framework/inferno-core/pull/787
* Add countdown for wait modals, with error message when modal expires by @ljtucker in https://github.com/inferno-framework/inferno-core/pull/786
* Added Attestation banner by @ljtucker in https://github.com/inferno-framework/inferno-core/pull/788
* ID-158: Frontend dependency updates by @karlnaden in https://github.com/inferno-framework/inferno-core/pull/789
* ID-163: update sidekiq by @karlnaden in https://github.com/inferno-framework/inferno-core/pull/793
* ID-162: Make accordion summary text selectable by @karlnaden in https://github.com/inferno-framework/inferno-core/pull/792
* ID-161: puma dependency update by @karlnaden in https://github.com/inferno-framework/inferno-core/pull/791
* ID-159: Update the docs publishing pipeline by @karlnaden in https://github.com/inferno-framework/inferno-core/pull/790

## 1.3.1
* Allow checkbox inputs to be suppressed by the enable_when feature by @karlnaden in https://github.com/inferno-framework/inferno-core/pull/784

## 1.3.0
* Add enable_when attribute to the input by @projkov in https://github.com/inferno-framework/inferno-core/pull/758
* ID-45: Improve session compare csv file by @karlnaden in https://github.com/inferno-framework/inferno-core/pull/780

## 1.2.2
* Bunp dependency versions by @FlexonyoPizza in https://github.com/inferno-framework/inferno-core/pull/778

## 1.2.1
* ID-45: session compare - sort based on normalized messages (fix) by @karlnaden in https://github.com/inferno-framework/inferno-core/pull/775

## 1.2.0
* ID-97: allow a result_message to be provided on resume routes by @karlnaden in https://github.com/inferno-framework/inferno-core/pull/773
* Fix must support navigation for Bundle entry type slice sub-elements by @abhinandan2012 in https://github.com/inferno-framework/inferno-core/pull/770
* ID-45: Session CLI and Scripted Execution by @karlnaden in https://github.com/inferno-framework/inferno-core/pull/760

## 1.1.2
* Add simulation verification flag to groups by @ljtucker in https://github.com/inferno-framework/inferno-core/pull/768

## 1.1.1
* ID-64: Add PUT request method to HTTP client DSL by @abhinandan2012 in https://github.com/inferno-framework/inferno-core/pull/761
* ID-84: Add "no error messages" assertion by @karlnaden in https://github.com/inferno-framework/inferno-core/pull/764
* ID-75: Created Simulation Verification flag for test cards by @ljtucker in https://github.com/inferno-framework/inferno-core/pull/763
* ID-93: add parsed_json_if_valid convience assertion method by @karlnaden in https://github.com/inferno-framework/inferno-core/pull/765
* ID-94: Support Logical Model Validation by @karlnaden in https://github.com/inferno-framework/inferno-core/pull/766

## 1.1.0
* Filter messages for resource references to match validation of base-l… by @ljtucker in https://github.com/inferno-framework/inferno-core/pull/753

## 1.0.8
* Add path to matching_type_slice by @yunwwang in https://github.com/inferno-framework/inferno-core/pull/757
* ID-2 Handle Bundle entries missing resource safely by @abhinandan2012 in https://github.com/inferno-framework/inferno-core/pull/756

## 1.0.7
* ID-20: Add new format for known URL Unresolved Message to suppression list by @ljtucker in https://github.com/inferno-framework/inferno-core/pull/752

## 1.0.6
* FI-4235: Add link to validator in readme by @Jammjammjamm in https://github.com/inferno-framework/inferno-core/pull/739
* FI-4258: Update fhir resource navigation by @Jammjammjamm in https://github.com/inferno-framework/inferno-core/pull/740
* FI-4259: ResultCollection clean up by @Jammjammjamm in https://github.com/inferno-framework/inferno-core/pull/741
* FI-3819: Rename view only to read only by @AlyssaWang in https://github.com/inferno-framework/inferno-core/pull/743
* FI-3819: Update view only color by @AlyssaWang in https://github.com/inferno-framework/inferno-core/pull/742

## 1.0.5
* FI-4190: Add requirements spreadsheet template by @karlnaden in https://github.com/inferno-framework/inferno-core/pull/735

## 1.0.4
* FI-4253: Fix test suite API performance issue by @Jammjammjamm in https://github.com/inferno-framework/inferno-core/pull/736

## 1.0.3
* FI-4252: Use a temporary redirect for root test kit page by @Jammjammjamm in https://github.com/inferno-framework/inferno-core/pull/733

## 1.0.2
* Add css to gemspec by @Jammjammjamm in https://github.com/inferno-framework/inferno-core/pull/731

## 1.0.1
* Fix a gem publishing issue by @Jammjammjamm in https://github.com/inferno-framework/inferno-core/pull/729

## 1.0.0
* FI-3815: Add rspec enhancements to `inferno new` template by @Shaumik-Ashraf in https://github.com/inferno-framework/inferno-core/pull/719
* FI-4133: Update test suite pages by @Jammjammjamm in https://github.com/inferno-framework/inferno-core/pull/724
* FI-4226: Update front end dependencies by @AlyssaWang in https://github.com/inferno-framework/inferno-core/pull/725
* Fix publish template script by @Shaumik-Ashraf in https://github.com/inferno-framework/inferno-core/pull/723
* FI-2596: Provide Inputs at Session Creation by @vanessuniq in https://github.com/inferno-framework/inferno-core/pull/726
* FI-4242: Filter runnable requirements in serializers by @Jammjammjamm in https://github.com/inferno-framework/inferno-core/pull/727

## 0.6.17
* FI-4158: Fix Auth Info inputs not setting presets by @AlyssaWang in https://github.com/inferno-framework/inferno-core/pull/717
* FI-4175: Revert not tested requirements to simple view by @AlyssaWang in https://github.com/inferno-framework/inferno-core/pull/718
* FI-4208: Look outside current working directory for short id map by @Jammjammjamm in https://github.com/inferno-framework/inferno-core/pull/720
* FI-4199: Remove requirements feature flag by @Jammjammjamm in https://github.com/inferno-framework/inferno-core/pull/721

## 0.6.16
* FI-4033: Update validator context naming to match HL7 validator core 6.5.19 by @vanessuniq in https://github.com/inferno-framework/inferno-core/pull/709
* FI-4169: Support non-numeric requirement ids by @Jammjammjamm in https://github.com/inferno-framework/inferno-core/pull/712
* FI-4191: Fix requirements loading by @Jammjammjamm in https://github.com/inferno-framework/inferno-core/pull/713
* Fix navigator issue for patternIdentifier slices by @yunwwang in https://github.com/inferno-framework/inferno-core/pull/715
* FI-4192: Remove deprecation warnings by @Jammjammjamm in https://github.com/inferno-framework/inferno-core/pull/714

## 0.6.15
* Improve description of assert_valid_resource by @arscan in https://github.com/inferno-framework/inferno-core/pull/707
* FI-4179: Refactor requirements button by @AlyssaWang in https://github.com/inferno-framework/inferno-core/pull/706
* FI-4181: Make unmatched requirement ids a warning rather than an error by @Jammjammjamm in https://github.com/inferno-framework/inferno-core/pull/710
* FI-4178: Verify subrequirements by @Jammjammjamm in https://github.com/inferno-framework/inferno-core/pull/708

## 0.6.14
* FI-4180: Prevent loading requirements from vendor directory by @Jammjammjamm in https://github.com/inferno-framework/inferno-core/pull/704
* FI-4123: Fix requirements linking to wrong test tab by @AlyssaWang in https://github.com/inferno-framework/inferno-core/pull/697
* FI-4129: Add specification filter to requirements by @AlyssaWang in https://github.com/inferno-framework/inferno-core/pull/694

## 0.6.13
* FI-4167: Support MustSupport element in extension by @yunwwang in https://github.com/inferno-framework/inferno-core/pull/696
* FI-4171: Fix requirements loading issues by @Jammjammjamm in https://github.com/inferno-framework/inferno-core/pull/698
* FI-4172: Add not-tested requirement fields to JSON API by @Jammjammjamm in https://github.com/inferno-framework/inferno-core/pull/699
* FI-4168: Support actor subrequirements by @Jammjammjamm in https://github.com/inferno-framework/inferno-core/pull/700
* FI-4173: Allow requirements to have multiple actors by @Jammjammjamm in https://github.com/inferno-framework/inferno-core/pull/701
* FI-4177: Add error handling to requirements loading by @Jammjammjamm in https://github.com/inferno-framework/inferno-core/pull/702

## 0.6.12
* FI-3909: Handle Large Inputs/Outputs in Results by @vanessuniq in https://github.com/inferno-framework/inferno-core/pull/686
* FI-4050: Dynamically look up FHIR/HTTP clients by @Jammjammjamm in https://github.com/inferno-framework/inferno-core/pull/691
* FI-4046: Support Long Runnable IDs Without DB Schema Change by @vanessuniq in https://github.com/inferno-framework/inferno-core/pull/689
* FI-4117: Add Custom Configuration Support to CLI Evaluator by @vanessuniq in https://github.com/inferno-framework/inferno-core/pull/693
* FI-3941: Create requirements dialog by @AlyssaWang in https://github.com/inferno-framework/inferno-core/pull/690
* FI-3943: Add requirements coverage command by @Jammjammjamm in https://github.com/inferno-framework/inferno-core/pull/692

## 0.6.11
* FI-4120: Add requirements feature flag by @Jammjammjamm in https://github.com/inferno-framework/inferno-core/pull/685
* FI-4022 Support complex presets in Execute CLI by @Shaumik-Ashraf in https://github.com/inferno-framework/inferno-core/pull/684
* FI-4120: Add requirements routes to feature flag by @Jammjammjamm in https://github.com/inferno-framework/inferno-core/pull/687
* FI-3941: Add specification requirements page by @AlyssaWang in https://github.com/inferno-framework/inferno-core/pull/679

## 0.6.10
* FI-3950: Handle Error message in evaluator CLI when fhirpath service not running is unclear by @jhlee-mitre in https://github.com/inferno-framework/inferno-core/pull/667
* FI-3790: Add ability to hide optional or locked inputs by @vanessuniq in https://github.com/inferno-framework/inferno-core/pull/647
* Improve error handling on validator request by @chris-at-work in https://github.com/inferno-framework/inferno-core/pull/663
* FI-3833: doc guidance by @edeyoung in https://github.com/inferno-framework/inferno-core/pull/661
* FI-3599: Upgrade React Router to v7 by @AlyssaWang in https://github.com/inferno-framework/inferno-core/pull/650
* Bump react-router from 7.4.0 to 7.5.2 by @dependabot in https://github.com/inferno-framework/inferno-core/pull/675
* Refine and Clean-up evaluator messages by @jhlee-mitre in https://github.com/inferno-framework/inferno-core/pull/672
* FI-4047: Improve Requirement ID Expansion by @vanessuniq in https://github.com/inferno-framework/inferno-core/pull/676
* FI-3869: Add help dialog by @AlyssaWang in https://github.com/inferno-framework/inferno-core/pull/660
* FI-3604: Run evaluate without test kit using tmp dir by @Shaumik-Ashraf in https://github.com/inferno-framework/inferno-core/pull/674
* FI-3942: Requirements CSV export command by @Jammjammjamm in https://github.com/inferno-framework/inferno-core/pull/678
* FI-3816: Lock Short IDs by @vanessuniq in https://github.com/inferno-framework/inferno-core/pull/677
* FI-4106: Handle not tested requirements by @Jammjammjamm in https://github.com/inferno-framework/inferno-core/pull/680
* FI-4107: Serialize runnable requirement ids by @Jammjammjamm in https://github.com/inferno-framework/inferno-core/pull/681
* FI-4115: Fix loading arbitrary data sets by @Jammjammjamm in https://github.com/inferno-framework/inferno-core/pull/682

## 0.6.9
* FI-3867: Add new env var to validator dockerfile to disable presets by @dehall in https://github.com/inferno-framework/inferno-core/pull/664
* FI-3600: Requirements Support by @vanessuniq in https://github.com/inferno-framework/inferno-core/pull/588
* FI-3558 migrate evaluation rule 4 of 4 by @jhlee-mitre in https://github.com/inferno-framework/inferno-core/pull/636
* FI-3889: Update template to use auth info by @vanessuniq in https://github.com/inferno-framework/inferno-core/pull/665
* Fix for requirements loading twice by @dehall in https://github.com/inferno-framework/inferno-core/pull/666
* FI-3939: Add support for requirement sets by @Jammjammjamm in https://github.com/inferno-framework/inferno-core/pull/669
* FI-3813: MustSupport logic fixes by @dehall in https://github.com/inferno-framework/inferno-core/pull/659

## 0.6.8
* FI-3557 Migrate Evaluator rules to inferno core [3 of 4] by @jhlee-mitre in https://github.com/inferno-framework/inferno-core/pull/604
* FI-3908: Change how evaluator CLI requires repositories, fixing migrate task by @dehall in https://github.com/inferno-framework/inferno-core/pull/654
* Bump nokogiri from 1.18.3 to 1.18.4 by @dependabot in https://github.com/inferno-framework/inferno-core/pull/655
* FI-3880: Fix auth info submit disabling erroneously by @AlyssaWang in https://github.com/inferno-framework/inferno-core/pull/653

## 0.6.7
* FI-3757: Allow setting suite defaults in UI by @AlyssaWang in https://github.com/inferno-framework/inferno-core/pull/642
* FI-3626: Integrate validator service into evaluator CLI by @dehall in https://github.com/inferno-framework/inferno-core/pull/639
* FI-3882: Handle AuthInfo date parsing errors by @Jammjammjamm in https://github.com/inferno-framework/inferno-core/pull/648

## 0.6.6
* FI-3775: Upgrade github-pages to 232 to Support Ruby 3.3 for Local YARD Documentation by @vanessuniq in https://github.com/inferno-framework/inferno-core/pull/640
* Revert "FI-3652: Redirect new session button (#605)" by @Jammjammjamm in https://github.com/inferno-framework/inferno-core/pull/643
* Bump rack from 2.2.12 to 2.2.13 by @dependabot in https://github.com/inferno-framework/inferno-core/pull/645
* FI-3821: Fix IG file loading by @Jammjammjamm in https://github.com/inferno-framework/inferno-core/pull/644

## 0.6.5
* FI-3487: Fix response content types by @Jammjammjamm in https://github.com/inferno-framework/inferno-core/pull/616
* FI-2783: Turn off Accept Charset Request Header by @vanessuniq in https://github.com/inferno-framework/inferno-core/pull/620
* FI-3714: Add method to remove runnables by @Jammjammjamm in https://github.com/inferno-framework/inferno-core/pull/628
* FI-3731: Modify cursor behavior to allow tooltips in report by @AlyssaWang in https://github.com/inferno-framework/inferno-core/pull/625
* FI-3652: Redirect new session button by @AlyssaWang in https://github.com/inferno-framework/inferno-core/pull/605
* FI-2697: Ignore Unresolved URL Error Messages from Validator by @vanessuniq in https://github.com/inferno-framework/inferno-core/pull/626
* FI-3473: Add INFERNO_HOST to Template by @vanessuniq in https://github.com/inferno-framework/inferno-core/pull/627
* FI-3778: Allow skip and omit to take blocks by @Jammjammjamm in https://github.com/inferno-framework/inferno-core/pull/631
* FI-3713: Delete empty fields from JSON inputs by @AlyssaWang in https://github.com/inferno-framework/inferno-core/pull/632
* FI-3715: Add Method to Replace Runnables by @vanessuniq in https://github.com/inferno-framework/inferno-core/pull/629
* FI-3428: Implement view-only session sharing by @AlyssaWang in https://github.com/inferno-framework/inferno-core/pull/585
* FI-3762: Improve IG file loading by @Jammjammjamm in https://github.com/inferno-framework/inferno-core/pull/630
* Fi 3789 add reoder runnable method by @vanessuniq in https://github.com/inferno-framework/inferno-core/pull/634
* FI-3791: Add check to JSON parsing for non-JSON strings by @AlyssaWang in https://github.com/inferno-framework/inferno-core/pull/633
* FI-3722: Add branch for built UI by @Jammjammjamm in https://github.com/inferno-framework/inferno-core/pull/637
* FI-3771: Deprecate legacy validator by @Jammjammjamm in https://github.com/inferno-framework/inferno-core/pull/635
* FI-3063: Add MustSupport assertion by @dehall in https://github.com/inferno-framework/inferno-core/pull/622

## 0.6.4
* FI-3756: Add suite option default by @Jammjammjamm in https://github.com/inferno-framework/inferno-core/pull/623

## 0.6.3
* fi-3227 Add docs to template. by @arscan in https://github.com/inferno-framework/inferno-core/pull/606
* Set Ruby to 3.3.6 in Thor CI Template by @Shaumik-Ashraf in https://github.com/inferno-framework/inferno-core/pull/608
* FI-3710: Auth info fixes by @Jammjammjamm in https://github.com/inferno-framework/inferno-core/pull/602
* FI-3678: Update runnable context to support use when describing non-runnables by @Jammjammjamm in https://github.com/inferno-framework/inferno-core/pull/607
* Bump vite from 5.4.7 to 5.4.14 by @dependabot in https://github.com/inferno-framework/inferno-core/pull/609
* Bump rollup from 2.79.1 to 4.22.4 by @dependabot in https://github.com/inferno-framework/inferno-core/pull/610
* Bump cookie and express by @dependabot in https://github.com/inferno-framework/inferno-core/pull/612
* Bump vitest and @vitest/coverage-v8 by @dependabot in https://github.com/inferno-framework/inferno-core/pull/611
* FI-3608: Resolve remaining npm audit errors by @AlyssaWang in https://github.com/inferno-framework/inferno-core/pull/613
* FI-3732: Add scratch to runnable context by @Jammjammjamm in https://github.com/inferno-framework/inferno-core/pull/614
* Make publish-docs-wiki action optional by @Shaumik-Ashraf in https://github.com/inferno-framework/inferno-core/pull/617
* Fix Thor Template Dockerfile by @Shaumik-Ashraf in https://github.com/inferno-framework/inferno-core/pull/615

## 0.6.2
* FI-3724: Migrate changes by @Jammjammjamm in https://github.com/inferno-framework/inferno-core/pull/601
  + FI-3556 - migrate MS support by @dehall
  + FI-3653 - lock authinfo inputs by @AlyssaWang
  + FI-3441 - migrate evaluator rules 1/4 by @jhlee-mitre
  + FI-3637 - add fetch bundle resources by @vanessuniq
  + FI-3694 - remove duplicate presets by @vanessuniq

## 0.6.1
* Pin concurrent-ruby to 1.3.4 by @Shaumik-Ashraf in https://github.com/inferno-framework/inferno-core/pull/596
* FI-3178: Validate Resource Without Validation Messages by @vanessuniq in https://github.com/inferno-framework/inferno-core/pull/595

## 0.6.0
* FI-3395 Fix suite describe with routes by @Shaumik-Ashraf in https://github.com/inferno-framework/inferno-core/pull/577
* FI-3588: Use git for files in test kit gemspecs by @Jammjammjamm in https://github.com/inferno-framework/inferno-core/pull/578
* FI-3302: Add CI actions to template by @Jammjammjamm in https://github.com/inferno-framework/inferno-core/pull/574
* FI-3643: Check input components for auth by @AlyssaWang in https://github.com/inferno-framework/inferno-core/pull/587
* FI-3338: Create common test kit specs by @Jammjammjamm in https://github.com/inferno-framework/inferno-core/pull/586
* FI-3360: Update ruby by @Jammjammjamm in https://github.com/inferno-framework/inferno-core/pull/589
* FI-3628: Add check for locked input in checkbox group by @AlyssaWang in https://github.com/inferno-framework/inferno-core/pull/590
* FI-3598: Add title to auth inputs and consolidate input modes by @AlyssaWang in https://github.com/inferno-framework/inferno-core/pull/591
* Change ruby to 3.3.6 in docs.yml by @Shaumik-Ashraf in https://github.com/inferno-framework/inferno-core/pull/593

## 0.5.4
* FI-3565: Upgrade validator dockerfile to match upstream by @dehall in https://github.com/inferno-framework/inferno-core/pull/576
* FI-3440: Add IG entity and repository, integrated into Evaluate task by @dehall in https://github.com/inferno-framework/inferno-core/pull/573
* Fi 3597 fix js build by @Jammjammjamm in https://github.com/inferno-framework/inferno-core/pull/579

## 0.5.3
* FI-2748: Add TestKit to template by @Jammjammjamm in https://github.com/inferno-framework/inferno-core/pull/561
* FI-3550: Handle optional waiting results by @Jammjammjamm in https://github.com/inferno-framework/inferno-core/pull/570
* Fix SuiteEndpoint docs by @Shaumik-Ashraf in https://github.com/inferno-framework/inferno-core/pull/571
* FI-3376 Migrate Evaluator CLI into inferno core CLI by @jhlee-mitre in https://github.com/inferno-framework/inferno-core/pull/557
* FI-3259: Include presets in gems by @Jammjammjamm in https://github.com/inferno-framework/inferno-core/pull/572
* FI-3261: Add markdown support to input descriptions by @AlyssaWang in https://github.com/inferno-framework/inferno-core/pull/546

## 0.5.2
* FI-3366: Fetch report date from test results by @AlyssaWang in https://github.com/inferno-framework/inferno-core/pull/567
* FI-3019: Add custom blockquote styles by @AlyssaWang in https://github.com/inferno-framework/inferno-core/pull/556
* FI-2622: Update meta tags for link unfurling by @AlyssaWang in https://github.com/inferno-framework/inferno-core/pull/553
* FI-2961 execute preset support by @Shaumik-Ashraf in https://github.com/inferno-framework/inferno-core/pull/565
* FI-3511: Fix json handling by @Jammjammjamm in https://github.com/inferno-framework/inferno-core/pull/568

## 0.5.1
* FI-3097: Maintain checkbox label colors on error by @AlyssaWang in https://github.com/inferno-framework/inferno-core/pull/537
* Fi 2962 execute outputters by @Shaumik-Ashraf in https://github.com/inferno-framework/inferno-core/pull/541
* FI-3469: Use provided auth input options by @AlyssaWang in https://github.com/inferno-framework/inferno-core/pull/560
* FI-3475: Unit testing improvements by @Jammjammjamm in https://github.com/inferno-framework/inferno-core/pull/559
* FI-3023: Add default env vars and documentation to validator dockerfile by @dehall in https://github.com/inferno-framework/inferno-core/pull/562
* Fix Inferno::Entities::TestSession docs by @Shaumik-Ashraf in https://github.com/inferno-framework/inferno-core/pull/563

## 0.5.0
* FI-3358: Check for Duplicate Ids in In-Memory Repositories by @vanessuniq in https://github.com/inferno-framework/inferno-core/pull/551
* FI-3223: Ensure Request Entity Verb Is Always Downcased by @vanessuniq in https://github.com/inferno-framework/inferno-core/pull/554
## 0.4.44
* FI-2937 inferno execute by @Shaumik-Ashraf in https://github.com/inferno-framework/inferno-core/pull/517
* FI-3104: Update React + other packages by @AlyssaWang in https://github.com/inferno-framework/inferno-core/pull/529
* FI-3188: Update documentation on cli_context options. by @arscan in https://github.com/inferno-framework/inferno-core/pull/535
* cli git ignore .gem by @rpassas in https://github.com/inferno-framework/inferno-core/pull/534
* FI-3076: Add FHIRPath Service to Template by @vanessuniq in https://github.com/inferno-framework/inferno-core/pull/532
* FI-3275 debug: inferno execute input validation by @Shaumik-Ashraf in https://github.com/inferno-framework/inferno-core/pull/542
* FI-3193 Add instruction to build Ruby Docs by @mrnosal in https://github.com/inferno-framework/inferno-core/pull/536
* FI-2609 : DSL Link Methods by @vanessuniq in https://github.com/inferno-framework/inferno-core/pull/521
* FI-3276: Fix AuthInfo Code Documentation by @vanessuniq in https://github.com/inferno-framework/inferno-core/pull/543
* FI-3286: Rename Auth Type dropdown input by @AlyssaWang in https://github.com/inferno-framework/inferno-core/pull/545
* FI-2685: Allow locking individual checkboxes by @AlyssaWang in https://github.com/inferno-framework/inferno-core/pull/522
* FI-3216: Update Ruby dependencies by @AlyssaWang in https://github.com/inferno-framework/inferno-core/pull/538
* FI-3285: Add fields to backend services access mode by @AlyssaWang in https://github.com/inferno-framework/inferno-core/pull/544
* FI-3241: Verify runnable id length by @Jammjammjamm in https://github.com/inferno-framework/inferno-core/pull/547
* FI-3182 Inferno execute unified short ids option by @Shaumik-Ashraf in https://github.com/inferno-framework/inferno-core/pull/540
* FI-3318: Fix erroneous submit disabling for checkbox inputs by @AlyssaWang in https://github.com/inferno-framework/inferno-core/pull/548
* FI-3367 Patch execute rollup by @Shaumik-Ashraf in https://github.com/inferno-framework/inferno-core/pull/550

## 0.4.43
* patch undefined method for nil on validator 500 response by @Shaumik-Ashraf in https://github.com/inferno-framework/inferno-core/pull/530
* FI-3172: Fix validator sessions by @Jammjammjamm in https://github.com/inferno-framework/inferno-core/pull/531

## 0.4.42
* FI-2887 Remove banner info from readme because that belongs in the docs site. by @arscan in https://github.com/inferno-framework/inferno-core/pull/527
* FI-3112: Fixed JWKS Template Path Used in Unit Tests by @vanessuniq in https://github.com/inferno-framework/inferno-core/pull/526

## 0.4.41
* Include JSON files in gem package by @vanessuniq in https://github.com/inferno-framework/inferno-core/pull/524

## 0.4.40
* Update README content; fix broken links and improve generally. by @arscan in https://github.com/inferno-framework/inferno-core/pull/511
* FI-2863: Added support for auth_info to fhir_client by @vanessuniq in https://github.com/inferno-framework/inferno-core/pull/512
* FI-2865: FHIR Client Auth Info Refresh by @vanessuniq in https://github.com/inferno-framework/inferno-core/pull/513
* FI-2910: Host JWKS for Client Assertion by @vanessuniq in https://github.com/inferno-framework/inferno-core/pull/515
* FI-2857: Add auth input option by @AlyssaWang in https://github.com/inferno-framework/inferno-core/pull/514
* FI-2990: Fix typo in Request Details Modal by @AlyssaWang in https://github.com/inferno-framework/inferno-core/pull/519
* FI-2728: Prevent Test Runner from Crashing When Validator Response Contains Bad Characters by @vanessuniq in https://github.com/inferno-framework/inferno-core/pull/518
* Fi-1930:  Custom Result Rollup by @vanessuniq in https://github.com/inferno-framework/inferno-core/pull/516
* FI-2750:  Add FHIRPath Support by @vanessuniq in https://github.com/inferno-framework/inferno-core/pull/520

## 0.4.39
* FI-2836: Fix double requests from suite endpoints by @Jammjammjamm in https://github.com/inferno-framework/inferno-core/pull/505
* Bump braces from 3.0.2 to 3.0.3 by @dependabot in https://github.com/inferno-framework/inferno-core/pull/506
* Bump ws from 7.5.9 to 7.5.10 by @dependabot in https://github.com/inferno-framework/inferno-core/pull/507
* Bump ws from 8.16.0 to 8.17.1 by @dependabot in https://github.com/inferno-framework/inferno-core/pull/508
* Fix typo 'requests' in inferno template by @Shaumik-Ashraf in https://github.com/inferno-framework/inferno-core/pull/509
* FI-2729: Remove footer mobile menu if empty by @AlyssaWang in https://github.com/inferno-framework/inferno-core/pull/494
* FI-2686: Automatically resize textareas by @AlyssaWang in https://github.com/inferno-framework/inferno-core/pull/491
* Make `bundle exec inferno start` work by @Shaumik-Ashraf in https://github.com/inferno-framework/inferno-core/pull/502
* FI-2787: AuthInfo input skeleton by @Jammjammjamm in https://github.com/inferno-framework/inferno-core/pull/503
* Remove ReactMarkdown in Inputs/Outputs by @jhlee-mitre in https://github.com/inferno-framework/inferno-core/pull/504

## 0.4.38
* FI-2765: Automatically run migrations by @Jammjammjamm in https://github.com/inferno-framework/inferno-core/pull/496
* FI-2753: Add hover effect to request details by @AlyssaWang in https://github.com/inferno-framework/inferno-core/pull/495
* FI-2754: Add lines count to request details by @AlyssaWang in https://github.com/inferno-framework/inferno-core/pull/493
* FI-2801: Fix validator service race condition by @Jammjammjamm in https://github.com/inferno-framework/inferno-core/pull/498
* FI-2688: Migrate template to HL7 validator wrapper by @dehall in https://github.com/inferno-framework/inferno-core/pull/492
* FI-2734: Fix single test run error by @AlyssaWang in https://github.com/inferno-framework/inferno-core/pull/500
* FI-2791: Revert resume test route refactor by @Jammjammjamm in https://github.com/inferno-framework/inferno-core/pull/497
* FI-2745: Skip loading validator sessions when using inferno console by @Jammjammjamm in https://github.com/inferno-framework/inferno-core/pull/499

# 0.4.37
Aligning changes with published gem - the previously published gem does not include all listed changes.

# 0.4.36
* FI-2533: Add general test endpoints by @Jammjammjamm in https://github.com/inferno-framework/inferno-core/pull/472
* FI-2525: Update colors in Core by @AlyssaWang in https://github.com/inferno-framework/inferno-core/pull/488
* FI-2647 Add TestKit metadata DRAFT by @arscan in https://github.com/inferno-framework/inferno-core/pull/476

# 0.4.35
* Bump follow-redirects from 1.15.5 to 1.15.6 by @dependabot in https://github.com/inferno-framework/inferno-core/pull/479
* Bump express from 4.18.3 to 4.19.2 by @dependabot in https://github.com/inferno-framework/inferno-core/pull/480
* Bump webpack-dev-middleware from 5.3.3 to 5.3.4 by @dependabot in https://github.com/inferno-framework/inferno-core/pull/481
* Bump vite by @dependabot in https://github.com/inferno-framework/inferno-core/pull/482
* Add note about replication error to DB docs by @dehall in https://github.com/inferno-framework/inferno-core/pull/484
* FI-2554: Remove trailing slash by @Jammjammjamm in https://github.com/inferno-framework/inferno-core/pull/485
* FI-2539: Add JSON and YAML file input options by @AlyssaWang in https://github.com/inferno-framework/inferno-core/pull/466
* FI-2538: Create new docs 404 page by @AlyssaWang in https://github.com/inferno-framework/inferno-core/pull/486
* FI-2540: Make input label sizes consistent by @AlyssaWang in https://github.com/inferno-framework/inferno-core/pull/469
* FI-2608: Update ctrl + enter run test hotkey by @AlyssaWang in https://github.com/inferno-framework/inferno-core/pull/483

# 0.4.34
* New template wording fix by @Shaumik-Ashraf in https://github.com/inferno-framework/inferno-core/pull/475
* Fi 2432 Sync Inferno Template by @Shaumik-Ashraf in https://github.com/inferno-framework/inferno-core/pull/439
* FI-2664: Prevent validator sessions from being created in test environment by @Jammjammjamm in https://github.com/inferno-framework/inferno-core/pull/477

# 0.4.33
* have gemspec include dotfiles from lib/inferno/apps/cli/templates/ by @Shaumik-Ashraf in https://github.com/inferno-framework/inferno-core/pull/470

# 0.4.32
* FI-2495: Create sessions via form POST by @Jammjammjamm in https://github.com/inferno-framework/inferno-core/pull/459
* FI-2156: Test kit dependency update script by @Jammjammjamm in https://github.com/inferno-framework/inferno-core/pull/457
* Update README.md.tt by @bmath10 in https://github.com/inferno-framework/inferno-core/pull/471
* FI-2349: Input Chaining Fix by @emichaud998 in https://github.com/inferno-framework/inferno-core/pull/437

# 0.4.31
* Fi 2576 inferno new gemspec patch by @Shaumik-Ashraf in https://github.com/inferno-framework/inferno-core/pull/465
* fix: id should be 36 char long by @rpassas in https://github.com/inferno-framework/inferno-core/pull/467

# 0.4.30
* FI-2485: Update mobile main test run button appearance by @AlyssaWang in https://github.com/inferno-framework/inferno-core/pull/455
* FI-2454: Add landing page and suite options skeletons by @AlyssaWang in https://github.com/inferno-framework/inferno-core/pull/453
* FI-2433: Collapse request details by @AlyssaWang in https://github.com/inferno-framework/inferno-core/pull/448
* FI-2431 inferno new IG loading by @Shaumik-Ashraf in https://github.com/inferno-framework/inferno-core/pull/454
* Fi 2311 store session ids by @rpassas in https://github.com/inferno-framework/inferno-core/pull/427
* FI-2337: add disableDefaultResourceFetcher to fhir_resource_validator.cliContext defaults by @dehall in https://github.com/inferno-framework/inferno-core/pull/456
* Update new website link on old documentation site by @Shaumik-Ashraf in https://github.com/inferno-framework/inferno-core/pull/460
* FI-2490: Fix multiple test run results overlapping by @AlyssaWang in https://github.com/inferno-framework/inferno-core/pull/461
* FI-2338: New Dockerfile for validator by @dehall in https://github.com/inferno-framework/inferno-core/pull/458
* FI-2562: Fix incorrect progress status on run buttons by @AlyssaWang in https://github.com/inferno-framework/inferno-core/pull/462
* FI-2567: Fix client instance variables by @Jammjammjamm in https://github.com/inferno-framework/inferno-core/pull/464

# 0.4.29
* Add instructions for loading external test kits. by @arscan in https://github.com/inferno-framework/inferno-core/pull/450
* FI-2487: Revert "FI-2318 Allow for form data at session create endpoint (#429)" by @Jammjammjamm in https://github.com/inferno-framework/inferno-core/pull/451

# 0.4.28
* FI-2266: inferno new generator by @Shaumik-Ashraf in https://github.com/inferno-framework/inferno-core/pull/408
* FI-2222: no tests hang fix by @Shaumik-Ashraf in https://github.com/inferno-framework/inferno-core/pull/425
* FI-2318 Allow for form data at session create endpoint by @360dgries in https://github.com/inferno-framework/inferno-core/pull/429
* Fi 2413 optional groups prioritize pass by @Shaumik-Ashraf in https://github.com/inferno-framework/inferno-core/pull/431
* Bump vite from 3.2.7 to 3.2.8 by @dependabot in https://github.com/inferno-framework/inferno-core/pull/436
* Bump follow-redirects from 1.15.2 to 1.15.5 by @dependabot in https://github.com/inferno-framework/inferno-core/pull/435
* Fix typo in getting-started.md by @Shaumik-Ashraf in https://github.com/inferno-framework/inferno-core/pull/438
* FI-2405: Create skeleton loader for main app by @AlyssaWang in https://github.com/inferno-framework/inferno-core/pull/440
* Fi 2116 inferno version cli by @Shaumik-Ashraf in https://github.com/inferno-framework/inferno-core/pull/441
* Inferno Version RSpec Patch by @Shaumik-Ashraf in https://github.com/inferno-framework/inferno-core/pull/444
* FI-2202: Add reactgfm to ReactMarkdown components by @AlyssaWang in https://github.com/inferno-framework/inferno-core/pull/421
* fi-2237 setting default validator url by @rpassas in https://github.com/inferno-framework/inferno-core/pull/443
* FI-2434: Remove results from last test run query by @Jammjammjamm in https://github.com/inferno-framework/inferno-core/pull/434
* FI-2463 large request fix by @arscan in https://github.com/inferno-framework/inferno-core/pull/445
* FI-2468: Enable different test results in resume_test_route by @tstrass in https://github.com/inferno-framework/inferno-core/pull/446
* FI-2450: Change "2015 Edition Cures Update" to "ONC Certification Update" by @bmath10 in https://github.com/inferno-framework/inferno-core/pull/447

# 0.4.27
* FI-2395: Data rights legend by @bmath10 in https://github.com/inferno-framework/inferno-core/pull/424
* fi-2341 Update docs site to point to preview of new docs site. by @arscan in https://github.com/inferno-framework/inferno-core/pull/430
* FI-2426: Fix tagged request query in postgres by @Jammjammjamm in https://github.com/inferno-framework/inferno-core/pull/432

# 0.4.26
* FI-2392-header-jog by @AlyssaWang in https://github.com/inferno-framework/inferno-core/pull/422
* FI-2329 Add integer conversion to need_to_refresh? method by @360dgries in https://github.com/inferno-framework/inferno-core/pull/423
* FI-2396-redirect-session by @AlyssaWang in https://github.com/inferno-framework/inferno-core/pull/426
* FI-2182: Upgrade to TypeScript 5 by @AlyssaWang in https://github.com/inferno-framework/inferno-core/pull/418

# 0.4.25
* FI-2270: Migrate FI-1990, fix flicker by @AlyssaWang in https://github.com/inferno-framework/inferno-core/pull/409
* FI-2383: Force page reroute in header by @AlyssaWang in https://github.com/inferno-framework/inferno-core/pull/419
* FI-2236: Support arbitrary fields in HL7 validator cliContext by @dehall in https://github.com/inferno-framework/inferno-core/pull/413

# 0.4.24
* FI-2347: Set radio default input by @AlyssaWang in https://github.com/inferno-framework/inferno-core/pull/416

# 0.4.23
* FI-2233: New validation module for HL7 validator wrapper by @dehall in https://github.com/inferno-framework/inferno-core/pull/401
* FI-2091 Replaced docker-compose with docker compose by @360dgries in https://github.com/inferno-framework/inferno-core/pull/405
* Backend job to start up sessions on HL7 validator wrapper by @dehall in https://github.com/inferno-framework/inferno-core/pull/406
* Bump @adobe/css-tools from 4.2.0 to 4.3.2 by @dependabot in https://github.com/inferno-framework/inferno-core/pull/411
* Bump @babel/traverse from 7.22.4 to 7.23.5 by @dependabot in https://github.com/inferno-framework/inferno-core/pull/410
* Update null test by @AlyssaWang in https://github.com/inferno-framework/inferno-core/pull/412
* FI-2330: Request tags by @Jammjammjamm in https://github.com/inferno-framework/inferno-core/pull/407

# 0.4.22
* FI-2271: Update OAuth input requirements by @AlyssaWang in https://github.com/inferno-framework/inferno-core/pull/403

# 0.4.21
* FI-2075: Input validation by @AlyssaWang in https://github.com/inferno-framework/inferno-core/pull/388
* FI-2003: Fix Codecov flag settings by @AlyssaWang in https://github.com/inferno-framework/inferno-core/pull/394
* FI-2166: improve validator error handling without changing API by @dehall in https://github.com/inferno-framework/inferno-core/pull/397
* FI-2198 Markdown processing added to group level by @360dgries in https://github.com/inferno-framework/inferno-core/pull/399
* FI-2015 GET requests added to fhir_operation by @360dgries in https://github.com/inferno-framework/inferno-core/pull/380
* Fix npm install that fails due to wrong checksum in package-lock. by @arscan in https://github.com/inferno-framework/inferno-core/pull/400
* Added Documentation for Windows by @360dgries in https://github.com/inferno-framework/inferno-core/pull/375
* g10 preset updated with new bulk token endpoint by @rpassas

# 0.4.20
* FI-2077: Improve colors and contrasts for a11y by @AlyssaWang in
  https://github.com/inferno-framework/inferno-core/pull/392
* Revert "FI-2035: Improve error handling for validator errors (#379)" by
  @Jammjammjamm in https://github.com/inferno-framework/inferno-core/pull/393

# 0.4.19
* FI-2053: Fix inputs dialog overflow by @AlyssaWang in
  https://github.com/inferno-framework/inferno-core/pull/382
* FI-2038: Prevent modal close on edit by @AlyssaWang in
  https://github.com/inferno-framework/inferno-core/pull/383
* FI-2094: Improve tooltip a11y by @AlyssaWang in
  https://github.com/inferno-framework/inferno-core/pull/386
* FI-2035: Improve error handling for validator errors by @dehall in
  https://github.com/inferno-framework/inferno-core/pull/379
* FI-2070: Inferno Framework Documentation Advanced Test Features Information
  Fix by @emichaud998 in
  https://github.com/inferno-framework/inferno-core/pull/385
* FI-2041: Custom suites with no ids now throw standard error by @alisawallace
  in https://github.com/inferno-framework/inferno-core/pull/387
* FI-2156: Dependabot updates by @Jammjammjamm in
  https://github.com/inferno-framework/inferno-core/pull/390
* FI-2086: fix errors on webpack shutdown by @alisawallace in
  https://github.com/inferno-framework/inferno-core/pull/389

# 0.4.18
* Fix a bug which could prevent some test results from appearing until the page
  is reloaded.
* Add `vread`, `update`, `patch`, `history`, and system `search` interactions to
  the FHIR DSL.
* Fix a JSON parse error which could occur for OAuth Credentials inputs when
  switching between the normal input view and the JSON view.
* Make minor visual improvements.

# 0.4.17
* Fix a bug which prevented the swagger documentation from loading when no query
  parameters were provided.
* Update styling for suite and option selection pages.
* Log error and warning suite configurationt messages.

# 0.4.16
* Dynamically determine the Inferno base url in swagger docs.

# 0.4.15
* Fix the appearance of the suite options screen for smaller displays.

# 0.4.14
* Fix a misleading error message when validating resources against a base
  resource profile.
* Fix the appearance of the suite selection screen for smaller displays.

# 0.4.13
* Fix a bug which caused an error to appear in the UI while entering inputs into
  an input dialog which contains an oauth_credentials input.

# 0.4.12
* Add a checkbox input type.
* Update the UI to display input descriptions for radio button inputs.
* Add a link to the JSON API docs to the footer.
* Display a warning when a preset contains an unknown input.
* Add the ability to link to a test/group via its short id.

# 0.4.11
* Fix the `test_runs/:test_run_id/results` route.

# 0.4.10
* Add the `--watch` option to `inferno start` to automatically restart Inferno
  when files change.
* Update test sessions routes to look like `/:test_suite_id/:test_session_id`
  instead of `/test_sessions/:test_session_id`
* Shorted new test session ids.
* Update UI to show suite options page when a suite has a description.
* Fix a bug where clicking on the request/message icons would not change which
  details tab was displayed.
* Fix a bug which prevented the New Session button from starting a new session
  when only a single test suite is loaded.
* Fix a bug which caused snackbar notifications to appear above other modals.
* Display a timestamp with request details.
* Update documentation.

# 0.4.9
* Fix a bug which prevented `inferno suite describe` from working.
* Update documentation.
* Fix a bug which showed an empty options selection screen when navigating to a
  test suite with no options.
* Fix a nil-safety bug when a FHIR request does not return a FHIR resource.
* Display front end errors in the UI rather than just logging them in the
  console.

# 0.4.8
* Fix a bug which removed the refresh token during automatic refreshes if the
  token refresh response did not contain a new refresh token.
* Add the ability for presets to contain values which depend on the selected
  suite options.
* Prevent manually expanded groups from automatically closing when tests run.
* Display warning and error message indicators at the group level.
* Expand the clickable area for groups in the navigation tree.
* Update page titles.
* Update vulnerable dependencies.

# 0.4.7
* Add a home link to logo and suite title in header.
* Update the header to make to minimize size on mobile devices.
* Update the error message in response status and resource type assertions.

# 0.4.6
* Add DSL support for the FHIR batch/transaction interaction.

# 0.4.5
* Remove the copy button and url truncation from print view.
* Improve the display for runnables in the ruby console.
* Display in-progress icons for running tests.
* Indicate incoming requests with an icon rather than incoming/outgoing labels.
* Remove timestamps from headers and messages tables.
* Remove id/title tooltips.
* Automatically open groups with a skip result.
* Add DSL support for the FHIR create interaction.

# 0.4.4
* Update hanami-router to fix a bug which prevented Inferno from handling inputs
  containing `%` characters.

# 0.4.3
* Remove timestamps from headers and messages.

# 0.4.2
* Add a missing require to the session data repository.
* Fix UI bugs.

# 0.4.1
* Fix a routing issue which made Inferno unavailable on the root of a domain in
  test kits.
* Fix a bug which could cause flashing on the suite selection screen.

# 0.4.0
* **Breaking Change:** Inferno has been updated to use Ruby 3.1.
* Add the ability to use CTRL/CMD+Enter to submit inputs and start a test run.

# 0.3.12
* Fix the ordering of requests in the UI.
* Fix a memory leak.
* Fix the order in which `.env*` files are loaded.
* Add the ability to copy request urls from the Inferno UI.
* Add a toggle to the report view to show/hide messages and requests.
* Reduce the size of report pdfs.
* Add commands to the CLI to start inferno and required background services.
* Improve the Inferno UI for mobile devices.
* Various other UI improvements.

# 0.3.11
* Update fhir_models to address an issue where models were being instantiated
  slightly differently depending on whether they were instantiated from a string
  or a hash.
* Update the UI to sort the list of suites alphabetically.
* Fix an issue which prevented markdown tables from rendering in messages.
* Update the header's scrolling behavior.

# 0.3.10
* Fix a performance issue when creating a test run for a large test suites.
* Improve the test details UI.

# 0.3.9
* Improve options selection UI background color when a banner is used.
* Add suite_summary field that is displayed on suite options/landing page.

# 0.3.8
* Improve options selection UI.
* Fix bug where test count was not taking suite options into account.

# 0.3.7
* Fix bug displaying request details.

# 0.3.6
* Improve logic for automatically opening failed tests after test run.
* Improve accessibility for touch screen users.
* Add suite-configurable links to the footer.
* Fix bug where suite options did not properly filter sub-groups.
* Display selected options in header, if applicable.
* Display selected options in report, if applicable.
* Implement input filtered based on selected option.
* Improve option selection page.
* Update http client to automatically follow redirects.
* Visually improve request/message count badges for large numbers.
* Allow presets to use erb templates to allow environment-specific values.
* Allow API users to leave session creation request body empty.

# 0.3.5
* Add initial UI and JSON API support for suite options.
* Fix an issue which prevented users from selecting text in group item headers.
* Fix an issue where inputs added to a group after creation were not added to
  the group's children.
* Lock the `dry-container` version to prevent it from being updated to a version
  with breaking changes.

# 0.3.4

* Incorporate UI changes to improve info, warning, and error test message readability.
* Update to support running locally on M1 MacBooks.
* Update gem dependencies.
* Add deployment documentation - SSRF protection and SSL, database, and path
  configuration.
* Include links to Inferno's github repository and issues page in testing view.
* Improve frontend storage.
* Implement backend support for suite options: this allows test writers to specify which
  tests in a suite are executed and which validator to use during execution.
* Add touchscreen support.

# 0.3.3

* UI accessibility improvements.
* Force sending text/html Content-Type header for app root and session pages.

# 0.3.2

* Add IE meta tag.
* Add accessibility design and features to UI.
* Update to tests so missing named requests raise a skip instead of error.
* Update to test view so JSON requests are formatted more readably.
* Preset options now sorted and presented alphabetically.
* Various minor UI improvements.

# 0.3.1

* Fix a bug which prevented a session from loading if it had results which
  referred to a test which had been removed or whose id had changed.
* Fix an bug which caused only the first page to appear in the print report
  view.

# 0.3.0

* Various minor UI improvements
* Improve how inputs are handled in the backend so that the UI can display
  inputs exactly as received from the JSON api rather than needing to determine
  which inputs to display itself.
* Add the ability to specify the order in which inputs appear in the UI.
* Add the ability to copy/paste JSON/YAML versions of inputs in the UI.
* Update the preset input selection UI.
* Add inputs/outputs to test and report displays in the UI.
* Add the ability to display a custom banner at the top of the page.
* Update the UI for suite configuration messages. Info and warning messages will
  now be displayed in addition to error messages.
* Update the UI to not omit required indicators from locked inputs.
* Fix a bug where sometimes in an input would appear twice in the UI.
* Fix a bug where the *New Session* button was using the wrong url.
* Fix a bug where primitive extensions were stripped from resources before they
  were validated.
* Fix a bug where a test run could be created without all of the required
  inputs.

# 0.3.0.rc1
* Initial release candidate for 0.3.0

# 0.2.0

# 0.2.0.rc4

* Allow erb in db config.
* UI appearance updates and performance improvements.
* Update documentation.

# 0.2.0.rc3

* Update the UI to improve accessibility.
* Update the route users are redirected to after coming back to resume a waiting
  test.
* Add presets for US Core, SMART App Launch, and ONC Certification (g)(10) test
  kits to assist with development.

# 0.2.0.rc2

* Bust the bundle.js cache.
* Make entire test list item clickable.

# 0.2.0.rc1

* **Breaking Change:** Support hosting inferno on a non-root path. To support
  hosting inferno at a non-root path, it was necessary to change how inferno's
  static assets are being served. Any test kit upgrading to use version 0.2.0 or
  later of Inferno Core will need to replace `config.ru` with [the updated
  `config.ru` in the inferno
  template](https://raw.githubusercontent.com/inferno-framework/inferno-template/main/config.ru).
* Fix a bug which prevented individual tests from running.
* Add `version` field to test suites.
* Ui improvements.
* Retry database connections at startup.
* Support loading external test kits when developing Inferno Core.
* Add the ability to check test suite configuration. Currently only error
  messages are displayed in the UI.
* Add short identifiers to all tests in a test suite.
* Update the UI so that any groups marked `run_as_group` are displayed with all
  of their children, rather than requiring navigating into each child
  separately.
* Add a report view.
* Display Inferno Core and test kit versions in the UI.
* Support preset inputs.

# 0.1.3

* Fix a bug where `oauth_credentials` inputs were not locked when they should
  be.
* Fix a bug causing an error when cancelling tests.
* Fix a bug with how required inputs are determined.
* Remove 'required' label from radio buttons, and automatically select the first
  option if no default is specified.
* Major UI improvements. Changed location of run buttons and added a button to
  start a new test session in addition to cosmetic updates.
* Update ruby and js dependencies to address security vulnerabilities.

# 0.1.2

* Add the ability to cancel a test run.
* When configuration changes are applied to a runnable, they are now applied to
  all of its children.
* Update sidekiq.

# 0.1.1

* Add `input_instructions`, `short_title`, and `short_description` to runnables.
  UI for these attributes is not yet implemented.
* Fix an issue where Omit results had higher precedence than Pass results
* Add support for HTTP delete requests and streaming get requests
* Minor UI improvements
* Improve the UI for `oauth_credentials` inputs
* Allow tests/groups to be marked as optional

# 0.1.0

* Fix a display bug for url-encoded request bodies
* Minor UI improvements
* Display a modal when tests are in a wait state
* Add initial support for PostgreSQL
* Add support for radio button inputs
* Add a new `oauth_credentials` input type and the ability to automatically
  refresh OAuth2 access tokens

# 0.0.8

* Update Material UI to v5
* Various UI improvements
* Update fhir_client version
* Add support for search with POST to FHIR Client
* Add support for adding additional validation functions
* Fix issue where entire response bodies were always logged
* Fix a migration error

# 0.0.7

* Add [documentation in github pages](https://inferno-framework.github.io/inferno-core/)
* Add ability to lock inputs
* Add initial version of `inferno` CLI command.
  * **Breaking change:** migrations are no longer run automatically. They can be
    run manually with `inferno migrate`. This will also break unit tests in test
    kit repos. Test kit repos should add these lines above the line with
    `require 'inferno'` in `spec/spec_helper.rb`:
    ```
    require 'inferno/config/application'
    require 'inferno/utils/migration'
    Inferno::Utils::Migration.new.run
    ```

# 0.0.6

* Fix long request URLs pushing buttons off screen
* Add ability to declare inputs optional
* Prevent multiple simultaneous test runs within a single session
* Add ability to declare that tests must be run as a group
* Add temporary in-memory storage for use within a test run
* Add ability to configure tests

# 0.0.5

* Fix sidekiq dependency

# 0.0.4

* Add bearer token support to FHIR Client DSL
* Add ability to serve custom endpoints from a test suite
* Run tests asynchronously and support resuming a test run
* Add ability to set default input values
* Update UI to populate inputs with session data
* Update UI to distinguish between requests a test makes vs. those it uses

# 0.0.3

* Include factories in gem

# 0.0.2

* Initial working gem release

# 0.0.1

* Initial gem release
