📘 syntax: AgentTestingTools.fn.sh --request-tests --why <text> [--project <p>] [--file <changed-file>]... [--about <scratch-folder>] [--wait|--no-wait] [<test>...]
📘 syntax: AgentTestingTools.fn.sh --request-wording-comparison --why <text> (--arm <name>=<team-text-file> ... | --update-request <name>) [--case <name>]... [--preset <name>]... [--runs <n>] [--about <scratch-folder>]
📘 syntax: AgentTestingTools.fn.sh [--help-syntax]
📘 syntax: AgentTestingTools.fn.sh [--help]

		--request-tests --why <text> [--project <p>] [--file <changed-file>]... [--about <scratch-folder>] [--wait|--no-wait] [<test>...]
			Puts the tests into the one retest queue as the calling
			member's request, with the options and the rules of
			--retest-queue (`--by` is not given: the request is the
			member's), and files one inquiry into magic-tester's inbox
			that says who asks, for what, why, with which priority, and
			where the outcome is read (`--retest-result <id>`). A
			request the queue refuses queues nothing and asks nobody.
			The first line printed is the request's id, said as soon as
			the inquiry is filed; with `--wait` the call stays until
			the batch has run the request and says how it came out, and
			ends with rc 0 for a pass.

		--request-wording-comparison --why <text> (--arm <name>=<team-text-file> ... | --update-request <name>) [--case <name>]... [--preset <name>]... [--runs <n>] [--about <scratch-folder>]
			Puts a wording comparison of two team texts into the one retest
			queue, as the calling member’s request. Two or more `--arm`, the
			first the baseline, each giving the team text a model is given,
			or one `--update-request <name>` naming a skill update request of
			magic-librarian’s queue: the before arm is the skillset as it is
			and the after arm the same with that edit. `--case`, `--preset`
			and `--runs` go to the comparison as `AgentsWordingCompare.sh`
			takes them. Prints the request’s id. Its batch runs the tests first
			and the comparison after them. A test request that waits for the
			same copy overtakes it, and it runs again after that test. The
			outcome comes as one note into the asker’s inbox, and is read with
			`--retest-result <id>`. A finished comparison reads FINISHED-FULL,
			FINISHED-PARTIAL or FINISHED-EMPTY, and its line says why it is
			not FULL.

##  Summary:

		Any member's personal tool for a testing need: the way a member
		communicates a testing task to the testing system and to
		magic-tester. A tool that takes work in; nobody reads results
		from it.

##  Options:

		--request-tests --why <text> [--project <p>] [--file <changed-file>]... [--about <scratch-folder>] [--wait|--no-wait] [<test>...]
			Puts the tests into the one retest queue as the calling
			member's request, with the options and the rules of
			--retest-queue (`--by` is not given: the request is the
			member's), and files one inquiry into magic-tester's inbox
			that says who asks, for what, why, with which priority, and
			where the outcome is read (`--retest-result <id>`). A
			request the queue refuses queues nothing and asks nobody.
			The first line printed is the request's id, said as soon as
			the inquiry is filed; with `--wait` the call stays until
			the batch has run the request and says how it came out, and
			ends with rc 0 for a pass.

