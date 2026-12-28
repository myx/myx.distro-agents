📘 syntax: DistroAgentsDispatcher.fn.sh --spawn-prompt [--team-member <team-member>] [--from-stdin] [--from-file <path>] [--from-board <board-item-name> [--board-state <state>]...] [--from-vault <vault-item-name>] [--from-audit <audit-item-name>] [--session-thread:event-track|magic-team] [--session-name-or-comment <text>] [--description <text>] [--session-products <ids, comma list>] [<project selector words>...] [--wait]
📘 syntax: DistroAgentsDispatcher.fn.sh --spawn-session (--routine <selector>|--routine-default) [--routine-chain <routine>[,<routine>...]] [--session-thread:event-track|magic-team] [--session-name-or-comment <text>] [--description <text>] [--conversation <channel>:<thread-ts>]... [--spawn-cli-service <cli-name>] [--spawn-settings-workspace <workspace-name>] [--join-session <session-id>] [--handed-over-by <spawn-id>] [--participants <entry>[,<entry>...]|none] [--likely-permission <tool>:<target>]... [--likely-tool <tool>]... [--workers <n>] [--partition-scope <text>]... [<team-member>...]
📘 syntax: DistroAgentsDispatcher.fn.sh --shutdown-runs [--team-member <team-member>] [--execute]
📘 syntax: DistroAgentsDispatcher.fn.sh --spawn-plain-agent [--cli-preset <name>] [--settings-workspace <path>] [--thinking on|off] [--tools none|workspace] [--access-root <dir>[:ro]]... [--max-seconds <n>] (--from-stdin|--from-file <path>) [--batch-from <file> --batch-to <file> [--answer-form <regex>] [--workers <n>]]
📘 syntax: DistroAgentsDispatcher.fn.sh --send-duty-dispatch [--team-member <team-member>] <member> [<thread target>] --goal <text> --act-on <text> --reply <text>
📘 syntax: DistroAgentsDispatcher.fn.sh --duty-dispatch-count [--team-member <team-member>]
📘 syntax: DistroAgentsDispatcher.fn.sh --all-sessions [--team-member <team-member>] [--kind standalone|coworking|ad-hoc] [--scope this-session|own|member <team-member>|all]
📘 syntax: DistroAgentsDispatcher.fn.sh --active-sessions [--team-member <team-member>] [--kind standalone|coworking|ad-hoc] [--scope this-session|own|member <team-member>|all]
📘 syntax: DistroAgentsDispatcher.fn.sh --waiting-sessions [--team-member <team-member>] [--kind standalone|coworking|ad-hoc] [--scope this-session|own|member <team-member>|all]
📘 syntax: DistroAgentsDispatcher.fn.sh --list-session-runs [--team-member <team-member>]
📘 syntax: DistroAgentsDispatcher.fn.sh --camunda-diagram-sync-stale [--team-member <team-member>] <definitions-dir> <diagrams-dir>
📘 syntax: DistroAgentsDispatcher.fn.sh --session-record [--team-member <team-member>] <session-id> [--run]
📘 syntax: DistroAgentsDispatcher.fn.sh --routine-completed [--team-member <team-member>] <routine> --since \"<YYYY-MM-DD HH:MM>\"
📘 syntax: DistroAgentsDispatcher.fn.sh --current-flags [--team-member <team-member>]
📘 syntax: DistroAgentsDispatcher.fn.sh --override-flag [--team-member <team-member>] [--no] <flag> [<ttl>] [--days <n>] [--member <member>]
📘 syntax: DistroAgentsDispatcher.fn.sh --stop-sessions [--team-member <team-member>]
📘 syntax: DistroAgentsDispatcher.fn.sh --close-failed-sessions [--team-member <team-member>]
📘 syntax: DistroAgentsDispatcher.fn.sh --set-country [--team-member <team-member>] <iso-code-2-or-3-letters>
📘 syntax: DistroAgentsDispatcher.fn.sh --set-timezone [--team-member <team-member>] <tz-spec>
📘 syntax: DistroAgentsDispatcher.fn.sh --set-worktime [--team-member <team-member>] <start HH:MM> <until HH:MM> <days-of-week>
📘 syntax: DistroAgentsDispatcher.fn.sh --set-weekend [--team-member <team-member>] <days-of-week>
📘 syntax: DistroAgentsDispatcher.fn.sh --routine-due [--team-member <team-member>] [--read-only] <routine>
📘 syntax: DistroAgentsDispatcher.fn.sh --rebuild-stats [--team-member <team-member>]
📘 syntax: DistroAgentsDispatcher.fn.sh --stats-check [--team-member <team-member>]
📘 syntax: DistroAgentsDispatcher.fn.sh --run-stats [--team-member <team-member>] [--member <m>] [--routine <r>] [--status <s>] [--since <YYYY-MM-DD>] [--until <YYYY-MM-DD>]
📘 syntax: DistroAgentsDispatcher.fn.sh --run-history [--team-member <team-member>] [--member <m>] [--routine <r>] [--since <YYYY-MM-DD>] [--limit <n>]
📘 syntax: DistroAgentsDispatcher.fn.sh --routine-stats [--team-member <team-member>] [<routine>]
📘 syntax: DistroAgentsDispatcher.fn.sh --token-stats [--team-member <team-member>] --by day|weekday|hour|member|routine|preset|credential|session [--since <date>] [--until <date>] [--member <m>] [--routine <r>] [--preset <p>] [--credential <c>] [--average] [--share] [--cache]
📘 syntax: DistroAgentsDispatcher.fn.sh [--help-syntax [<op>]]
📘 syntax: DistroAgentsDispatcher.fn.sh [--help]

##  Summary:

		The runs of the team and everything about them: the sessions of this
		workspace and their runs, one session in full, the flags and the
		settings of the schedule, and the stats store derived from the run
		records. The spawn operations start a run; nothing here reads a
		transcript.

##  Options:

		--spawn-prompt [--from-stdin] [--from-file <path>] [--from-board <board-item-name> [--board-state <state>]...] [--from-vault <vault-item-name>] [--from-audit <audit-item-name>] [--session-thread:event-track|magic-team] [--session-name-or-comment <text>] [--description <text>] [--session-products <ids, comma list>] [<project selector words>...] [--wait]
			One prompt run against an agent CLI, the text read from the call or from
			an item of the board, the inbox or the vault. `--wait` stays until the
			run ends and brings its notice.

		--spawn-session (--routine <selector>|--routine-default) [--routine-chain <routine>[,<routine>...]] [--session-thread:event-track|magic-team] [--session-name-or-comment <text>] [--description <text>] [--conversation <channel>:<thread-ts>]... [--spawn-cli-service <cli-name>] [--spawn-settings-workspace <workspace-name>] [--join-session <session-id>] [--handed-over-by <spawn-id>] [--participants <entry>[,<entry>...]|none] [--likely-permission <tool>:<target>]... [--likely-tool <tool>]... [--workers <n>] [--partition-scope <text>]... [<team-member>...]
			A session of one routine's run, started for each team member named, or
			for the caller where none is: the work-session dispatch every routine
			runs under. Two or more members named, with no `--participants`, each get
			a session of their own, a coworking routine included. For ONE coworking session name
			the executor alone and give `--participants <member>,<member>`: the executor
			invites them into its one session thread. The participants the executor is to invite, and what the
			work likely needs, are checked and recorded, never started here.
			The task is read from standard input. With no task there, the whole
			`--description` is the task. `--handed-over-by` names the run whose
			handback started this session, kept on its records as `handed-over-by`.
			Project selector words, those of ListDistroProjects (`--select-*`,
			`--filter-*`, `--remove-*`), register the selected projects in the session.
			Words that select no project start nothing. The duty note chapter goes first in
			`CLAUDE.md` and `AGENTS.md` of each selected project. Where the new member does
			not hold Read on one, a start by `magic-coordinator` asks for it once and does
			not wait. Any other start warns and names the projects.
			`--session-thread:event-track` starts the session alone: its tracking
			thread only, no session thread, and no header in the team channel.
			`--session-thread:magic-team` is the ordinary start with a session
			thread of its own, as no option at all gives.
			`--conversation <channel>:<thread-ts>` names a thread the session
			continues, and is given again for each further thread. Exactly one
			thread is the request thread: the thread of the person's message the
			session is for. The session thread then opens as a reply inside it.
			Its posts land there, and so do its reports and questions where the
			person is the human-owner or holds tier-client or above. Where the
			request cannot be used, a warning says why, the brief carries
			`request_thread_not_used:`, and the session thread opens where it
			always did. A value in no such shape starts nothing.

		--shutdown-runs [--team-member <team-member>] [--execute]
			Reads out every live run of the workspace that would be ended, a line each, and
			ends nothing. With --execute it ends all of them now, itself included when it
			is one of them. Ending the whole workspace needs its own approval.

		--spawn-plain-agent [--cli-preset <name>] [--settings-workspace <path>] [--thinking on|off] [--tools none|workspace] [--access-root <dir>[:ro]]... [--max-seconds <n>] (--from-stdin|--from-file <path>) [--batch-from <file> --batch-to <file> [--answer-form <regex>] [--workers <n>]]
			One dispatch to a model with no team member loaded, its answer printed as the
			result, with no thinking text. It runs on the preset named, or on the one the
			tooling chooses by its marks, and is offered no tool unless --tools workspace.
			Its thinking follows the preset's PRESET_EFFORT: low, normal or high stands,
			and none, unset or no effort switches it off. --thinking off forces it off, and
			--thinking on leaves the effort to the preset as it stands.
			It opens no board item and no thread, and its run is recorded as a session the
			console lists. With --batch-from and --batch-to, one dispatch form holding
			{{input}} runs over each `<id>TAB<text>` line, one answer line each.
			--access-root <dir>[:ro] (repeatable, with --tools workspace) limits the run to those
			directories, read and write, or read only with `:ro`; with none it gets the wide set of a
			bare run. A client that cannot be limited is not started. --max-seconds <n> ends the run
			after that many seconds, and the call fails.

		--send-duty-dispatch <member> [<thread target>] --goal <text> --act-on <text> --reply <text>
			Sends one duty dispatch to a member's work-duty, which opens no session. It
			writes the dispatch as an inquiry in the member's inbox, posts one message that
			tags the member in the thread target (the caller's session thread by default),
			and prints the Wait source of that thread, so a Wait on it returns with the
			reply. A missing part is refused by name, with nothing written or posted. A
			dispatch still unanswered after MDAT_DUTY_DISPATCH_STALE_SECONDS (3600) is
			shown once in the dispatcher's Wait result. MDAT_DUTY_DISPATCH_HOURLY_CAP (30)
			bounds the dispatches of one dispatcher in an hour.

		--duty-dispatch-count
			The duty dispatches sent, one line a day, dispatcher and member:
			`<YYYY-MM-DD> <dispatcher> <member> <sent> <answered>`, tab-separated.

		--all-sessions [--kind standalone|coworking|ad-hoc] [--scope this-session|own|member <team-member>|all]
		--active-sessions [--kind standalone|coworking|ad-hoc] [--scope this-session|own|member <team-member>|all]
		--waiting-sessions [--kind standalone|coworking|ad-hoc] [--scope this-session|own|member <team-member>|all]
			The sessions of this workspace with their runs: the rows the manager's
			session list prints, with `--active-sessions` those not finished and
			with `--waiting-sessions` those that wait. The kind keeps one kind of
			session, read from the routine its run records; the scope narrows whose.

		--list-session-runs
			The runs this session may see, bound to the session of the call: its
			own runs and its sub-sessions, the public coworking sessions and the
			caller's own. Never another member's private session, unless the call is
			made in it. Takes no argument.

		--camunda-diagram-sync-stale <definitions-dir> <diagrams-dir>
			The BPMN and DMN diagrams older than the newest definition file, a row
			each. Read-only.

		--session-record <session-id> [--run]
			One session in full, or with `--run` one run of it: the rows the
			manager's session read prints.

		--routine-completed <routine> --since "<YYYY-MM-DD HH:MM>"
			The predecessor question: whether a run of a routine closed
			spawn-succeeded at or after a time. Prints the run and ends 0, else a
			NOT-COMPLETED line and ends 1.

		--current-flags
			The flags of the schedule now, derived from the settings and the clock:
			worktime, weekend, holidays, holding, emergency, overtime, learning,
			supervised and idle-tasks, a line each, `<flag>: yes|no`. Where the optional setting
			`MDAT_TOOLING_REQUESTS_EMAIL` is set, a last line says how a request to improve
			the tooling, or a hint of a problem in it, leaves the workspace:
			`tooling requests: send by email to <address> (DistroAgentsMail --email-send), once, with the evidence`.
			Read-only.

		--override-flag [--no] <flag> [<ttl>] [--days <n>] [--member <member>]
			An override of a flag: emergency, with a TTL; overtime; holidays, with a
			TTL or until cleared; holding, with a TTL or until cleared, under which
			the schedule does no board work and starts no session (no routine, supervision, pending item or
			duty; a running member's duty is told to go), and still closes dead runs and ends finished
			ones; only an `emergency` item passes, and only a call from comms starts
			magic-coordinator's duty; or learning; or supervised, which while it is on
			keeps one supervision session of this rig running; or idle-tasks, which
			while it is on lets the daily routine assign one idle task to a member with
			no work, and while it is off bans that; or planned-maintenance,
			with a TTL, under which the monitoring prints its alarms as muted. `--no` clears the
			override. `--days <n>` belongs to overtime alone and ends it n worktime
			starts ahead, the earlier end winning against a TTL.
			A flag set here asks the schedule thread once, and the thread stays while
			a flag that opens duties holds. `overtime` opens the duty of every magic
			member, as worktime does for every standing member (a magic or keeper member;
			no other member holds a duty). `vacation --member <member>` and
			`overtime --member <member>` are one member's own flags, each with a TTL or
			until cleared: a member on vacation holds no duty and the schedule starts
			nothing for it, and a member on overtime holds a duty out of worktime.
			`--days` is not for them. `emergency` opens the coordinator's, and another
			member's only for a direct task from the coordinator or a pending board
			task it owns marked `mark: emergency` or `mark: urgent`.
			While `emergency` holds, the emergency work comes before economy and process:
			less bureaucracy, fewer token-saving measures, less exposure to tooling
			faults -- longer waits, no avoidable restarts or rewinds, no extra inbox
			items or board steps that could become its blocker. Its effects beyond the
			starts above are planned, item S12.181 of the refactorings epic.

		--stop-sessions
			Stops the rig in order. It refuses unless `holding` holds, so the schedule
			starts nothing again, and it is the console's own: a member's session is
			refused, magic-coordinator's excepted. Then each live session of this
			workspace is dismissed first, so each run ends itself at its next Wait with
			its handback given, and the console stop (--manager-session-kill) takes only
			what did not go, a `finish` row each, and the schedule thread last. A
			session that could not be ended is a warning, and the answer is 1. To resume:
			the next ask starts a thread on the current code, then --override-flag --no
			holding.

		--close-failed-sessions
			Closes every failed session of this workspace with the console stop
			(--manager-session-kill), which reads it as finished from then on: a
			`finish` row each, then `closed <n> of <m> failed sessions`. A failed
			session has no process, so no `holding` is needed.

		--set-country <iso-code-2-or-3-letters>
		--set-timezone <tz-spec>
		--set-worktime <start HH:MM> <until HH:MM> <days-of-week>
		--set-weekend <days-of-week>
			The settings of the schedule, a person's configuration. Each prints the
			setting back as `<setting>: <value>`; a value of another form is refused
			and nothing is stored.

		--routine-due [--read-only] <routine>
			Whether a routine is due to start now by its own autorun declaration.
			Ends 0 due, 1 not due, 2 refused naming the predecessor that has not
			completed, 3 a call that could not be understood, or a routine whose
			`runs-at:` is not of its form.

		--rebuild-stats
		--stats-check
		--run-stats [--member <m>] [--routine <r>] [--status <s>] [--since <YYYY-MM-DD>] [--until <YYYY-MM-DD>]
		--run-history [--member <m>] [--routine <r>] [--since <YYYY-MM-DD>] [--limit <n>]
		--routine-stats [<routine>]
		--token-stats --by day|weekday|hour|member|routine|preset|credential|session [--since <date>] [--until <date>] [--member <m>] [--routine <r>] [--preset <p>] [--credential <c>] [--average] [--share] [--cache]
			The runs and stats store of `.local/agents`, an index derived from the
			run records and never a source. `--rebuild-stats` derives it whole,
			`--stats-check` compares it with a rebuild, and the four readers bring it
			up to date before they print. `--token-stats --average` prints the four
			token fields as the average of a run (whole tokens, 0 for a key with no run);
			`--share` adds two fields, the share of the `in` tokens of a key in the total
			of all keys and in the largest key, each in whole percent (of the averages
			with `--average`).
			`--cache` adds the cache-hit of a key before the shares: the cache-read
			tokens over all input tokens, in whole percent, 0 for no input. `--by session`
			gives a row for each session, so the hit is read per session.

##  Examples:

		# The sessions that wait, and one session in full
		`DistroAgentsDispatcher.fn.sh --waiting-sessions`
		`DistroAgentsDispatcher.fn.sh --session-record <session-id> --run`
		# Whether a routine is due, and whether its predecessor completed
		`DistroAgentsDispatcher.fn.sh --routine-due advance`
		`DistroAgentsDispatcher.fn.sh --routine-completed daily --since "2026-10-26 09:00"`
		# The flags now, then one of them overridden for an hour
		`DistroAgentsDispatcher.fn.sh --current-flags`
		`DistroAgentsDispatcher.fn.sh --override-flag emergency 3600`
		# The runs' own stats, and one token report by member
		`DistroAgentsDispatcher.fn.sh --run-stats --since 2026-10-01`
		`DistroAgentsDispatcher.fn.sh --token-stats --by member`
