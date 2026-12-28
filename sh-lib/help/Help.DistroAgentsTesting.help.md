📘 syntax: DistroAgentsTesting.fn.sh --send-report [--team-member <team-member>]
📘 syntax: DistroAgentsTesting.fn.sh --retest-queue [--by <who>] [--about <scratch-folder>] --why <text> [--project <p>] [--file <changed-file>]... [--wait|--no-wait] [<test>...]
📘 syntax: DistroAgentsTesting.fn.sh --retest-drain [--rest [--about <scratch-folder>]]
📘 syntax: DistroAgentsTesting.fn.sh --retest-result <request-id>...
📘 syntax: DistroAgentsTesting.fn.sh --retest-cancel <request-id>...
📘 syntax: DistroAgentsTesting.fn.sh --apply-tool <mark|level|plan|review|apply|release-now> [--repository <repository-path>] [--scratch <scratch-path>] [mark: <namespace>/<package>/<relative-path>...]
📘 syntax: DistroAgentsTesting.fn.sh --test-register [--team-member <team-member>] <test-id> --project <p> --script <path> [--functionality <f>] [--keyword <k>]... [--rig <path>] [--document <path>]... [--resource <path>]... [--nightly yes|no]
📘 syntax: DistroAgentsTesting.fn.sh --test-register [--team-member <team-member>] --from-folder <dir> --project <p> [--functionality <f>] [--keyword <k>]... [--rig <path>] [--document <path>]... [--resource <path>]... [--nightly yes|no]
📘 syntax: DistroAgentsTesting.fn.sh --test-update [--team-member <team-member>] <test-id> [--project <p>] [--script <path>] [--functionality <f>] [--keyword <k>]... [--rig <path>] [--document <path>]... [--resource <path>]... [--nightly yes|no]
📘 syntax: DistroAgentsTesting.fn.sh --test-unregister [--team-member <team-member>] <test-id>
📘 syntax: DistroAgentsTesting.fn.sh --test-invalidate [--team-member <team-member>] <test-id>
📘 syntax: DistroAgentsTesting.fn.sh --test-list [--team-member <team-member>] [--project <p>] [--namespace <n>] [--keyword <k>]
📘 syntax: DistroAgentsTesting.fn.sh --test-python [--team-member <team-member>] <lane-folder> [--python-version <3.n>] [--requirements <file>]... [--remove]
📘 syntax: DistroAgentsTesting.fn.sh --run-oldest-untested [--team-member <team-member>] [--wait|--no-wait]
📘 syntax: DistroAgentsTesting.fn.sh --run-all-nightly-regressions [--team-member <team-member>] [--wait|--no-wait]
📘 syntax: DistroAgentsTesting.fn.sh --skillset-validate-routine [--team-member <team-member>] <routine-file|--from-stdin>
📘 syntax: DistroAgentsTesting.fn.sh [--help-syntax [<op>]]
📘 syntax: DistroAgentsTesting.fn.sh [--help]

##  Summary:

		The testing system: the testbed, which knows every registered test and
		its pass record; the one retest queue and the batch that runs it; the
		report the coordinator reads; and the apply tool. A test is registered
		once, run by the batch, and asked about by its request id.

##  Options:

		--retest-queue [--by <who>] [--about <scratch-folder>] --why <text> [--project <p>] [--file <changed-file>]... [--wait|--no-wait] [<test>...]
			Puts the tests into the one retest queue as one request, with why and
			with the files that changed. The first line printed is the request's id;
			`--wait` stays until the batch has run it and says how it came out.
			A request that names tests runs those. One that names only files no
			test is known to cover runs every test not yet passed.

		--retest-drain [--rest [--about <scratch-folder>]]
			Runs the batch, one test after another, and ends when the queue is
			empty. `--rest` first, so a machine that has just worked does not run.

		--retest-result <request-id>...
			Where each request stands, a line each, and what a finished request's
			tests came to.

		--retest-cancel <request-id>...
			Cancels a request of the one retest queue by its id. A wording
			comparison that waits is answered FINISHED-EMPTY at once, and
			told to its asker. One that runs is marked to stop and ends
			FINISHED-EMPTY. A finished request keeps its result; a test
			request is refused.

		--send-report [--team-member <team-member>]
			The testing report, as the coordinator reads it, posted where the report
			belongs.

		--test-register <test-id> --project <p> --script <path> [--functionality <f>] [--keyword <k>]... [--rig <path>] [--document <path>]... [--resource <path>]... [--nightly yes|no]
		--test-register --from-folder <dir> --project <p> [--functionality <f>] [--keyword <k>]... [--rig <path>] [--document <path>]... [--resource <path>]... [--nightly yes|no]
			The metadata of one test, or of every `*.test.sh` of a folder in one
			call.

		--test-update <test-id> [--project <p>] [--script <path>] [--functionality <f>] [--keyword <k>]... [--rig <path>] [--document <path>]... [--resource <path>]... [--nightly yes|no]
			Changes the metadata of a registered test: the options of
			`--test-register`, a list replaced whole.

		--test-unregister <test-id>
			Takes a test out of the testbed. The test, its script and its pass
			record stay where they are.

		--test-invalidate <test-id>
			Drops the pass record of a registered test, so that the next batch runs
			it again.

		--test-python <lane-folder> [--python-version <3.n>] [--requirements <file>]... [--remove]
			The disposable Python of one test lane, in `<lane-folder>/python`, made
			by the workspace's embedded Python, on FreeBSD by the host's own
			`python3`, of the named version where one is given. Each `--requirements` file is
			installed into it. It prints the path of that python. `--remove` takes
			the environment away and leaves the folder.

		--test-list [--project <p>] [--namespace <n>] [--keyword <k>]
			The registered tests, with their stats and a short run history.

		--run-oldest-untested [--wait|--no-wait]
		--run-all-nightly-regressions [--wait|--no-wait]
			The oldest untested registered test, or every test eligible for the
			nightly, put into the retest queue.

		--skillset-validate-routine <routine-file|--from-stdin>
			Checks a routine file's front matter and required headers and reports
			what is missing or wrong, a row each; exit non-zero where any.
			Read-only. A `runs-at:` other than `none` beside an `executors:`
			that is `magic-team`, `*` or nothing, its own or its kind
			routine's, is refused by the validator. The autorun starts no
			routine whose executors is any of those, so the pair would start
			nothing.

		--apply-tool <mark|level|plan|review|apply|release-now> [--repository <repository-path>] [--scratch <scratch-path>] [mark: <namespace>/<package>/<relative-path>...]
			The beats of applying a lane's work to a repository, all of it under
			`.local/temp/live-apply.lock`: mark records a file's base, level brings
			the scratch packages level with live, plan is the dry run, review has
			the diff read, and apply writes the work back.
			Review writes the lane's diff, `base/` against `source/` over
			`changed-files.txt`, as `review.diff`. The team's review routine runs
			as a session of `magic-architect` with the diff as its scope, and its
			handback is the reply. The reply is kept in `review.txt` under the
			diff's checksum, up to its last verdict line. Review ends 0 on a last
			verdict line `VERDICT: PASS`, 4 on any other verdict, `VERDICT: RETURN`
			included, and 1 where the
			reader cannot be reached or the lane changes nothing. Apply refuses, with one
			line and rc 4, unless `review.txt` ends `VERDICT: PASS` for the diff as
			it is now, so an edit after the review needs a new review. The release
			candidate, `.local/agents/release-candidate/`, is applied with no
			review: each lane in it passed one when it was added.
			Level never removes a file a builder made: an unmarked file live does not
			hold is removed only where a level put it there and it is unchanged;
			any other reads `new, unmarked` and is kept.
			A file is removed when the scratch lists it in `removals.txt`, a path a
			line, and renamed when it lists `<old><TAB><new>` in `renames.txt`. The
			old path and a removed one are marked, with their base, and deleted from
			the scratch; the new path is marked with no base. Apply writes every file
			first and removes last. A removal or a rename source is taken only at
			its base: where live changed it, it is refused, and never merged. That
			is deliberate.
			A marked file that live no longer holds reads GONE on live, in level,
			plan and apply. A path outside packages.txt, with a `.` or `..` part, a
			blank or a symlink on live, and a case-only rename on macOS, are refused.
			Every listed path and every packages.txt row carries its namespace:
			`<namespace>/<package>/<relative-path>`, and `<namespace>/<package>`.
			The scratch holds `source/<namespace>/<package>/...` and its base tree
			`base/<namespace>/<package>/...`, so a change in any namespace applies.
			Each step is added to `applied-steps.txt` in the scratch before it is
			made, tagged with a checksum of this work's order and lists. An apply
			that stopped is run again and skips a step of the same work that is
			recorded and already true on live. The lock holds an `owner` file, and
			every exit gives it back. plan and apply need `packages.txt`.
			Exit status of apply: 0 done; 1 a fault of the call or the scratch;
			2 the apply order is not the changed list; 3 the lock stays taken;
			4 refused, nothing done; 5 stopped part way; 6 a removed file is still
			on live; 7 a shell file put in place does not parse on live; 129, 130
			or 143 ended by a hangup, an interrupt or TERM.
			release-now asks for the release candidate, `.local/agents/release-candidate/`,
			to be applied at the schedule's next pass instead of at the next worktime
			start. It only writes the request, `release-request.stamp`, and refuses
			where the candidate lists no change; it takes no other word. The pass
			applies the candidate and reports the result to the event-track.

##  Examples:

		# Ask for a retest of the tests a change touched, and bring the outcome
		`DistroAgentsTesting.fn.sh --retest-queue --why "the queue fix" --project myx.distro-agents --file sh-scripts/DistroAgentsTesting.fn.sh --wait`
		# One test's metadata, then the list that shows it
		`DistroAgentsTesting.fn.sh --test-register AgentsHelpFormsCheck --project myx.distro-agents --script sh-test/help/AgentsHelpFormsCheck.test.sh`
		`DistroAgentsTesting.fn.sh --test-list --project myx.distro-agents`
		# Drop a pass record so the next batch runs it, then run the batch
		`DistroAgentsTesting.fn.sh --test-invalidate AgentsHelpFormsCheck`
		`DistroAgentsTesting.fn.sh --retest-drain`
