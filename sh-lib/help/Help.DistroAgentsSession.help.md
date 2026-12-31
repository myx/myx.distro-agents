📘 syntax: DistroAgentsSession.fn.sh --append-transcript [--team-member <team-member>] [--of-session <session-id>] [--speaker <speaker-name>] [--timestamp <ISO-UTC-date-time>] (--message <verbatim-text>|--from-stdin|--from-file <path>) [--transcript-name <transcript-file-name>] [--create]
📘 syntax: DistroAgentsSession.fn.sh --wait-for-input [--team-member <team-member>] [--wait-default|--wait-continue|--wait-replace|--wait-once|--read-from-sources|--sources-add|--sources-drop|--sources-reset|--unwait <kind>:<target> --wait-session-id <session-id>] [--wait-source <kind>:<target>]... [--wait-timeout <seconds>] [--wait-poll-interval <seconds>] [--wait-since-utime <epoch>] [--wait-addressee <slack-user-id>] [--wait-include-own] [--wait-react-seen <ids>] [--wait-react-note <ids>] [--wait-react-done <ids>] [--wait-react-wait <ids>] [--wait-collect <seconds>]
📘 syntax: DistroAgentsSession.fn.sh --wait-for-input [--team-member <team-member>] --wait-list-sources
📘 syntax: DistroAgentsSession.fn.sh --get-routine-text [--team-member <team-member>] <routine-selector>
📘 syntax: DistroAgentsSession.fn.sh --routine-run-inline [--team-member <team-member>] <routine-selector>
📘 syntax: DistroAgentsSession.fn.sh --get-session-channel-id [--team-member <team-member>]
📘 syntax: DistroAgentsSession.fn.sh --post-session-channel [--team-member <team-member>] [--address-to <team-member>]... [--identity-bot] (<text...>|--from-stdin)
📘 syntax: DistroAgentsSession.fn.sh --post-tier-message [--team-member <team-member>] [--address-to <team-member>]... --from-stdin
📘 syntax: DistroAgentsSession.fn.sh --get-session-thread [--team-member <team-member>] [--own]
📘 syntax: DistroAgentsSession.fn.sh --settle-pending-reply [--team-member <team-member>] <pending-id> --reason <text> [--withdraw]
📘 syntax: DistroAgentsSession.fn.sh --dismiss-owed-reply [--team-member <team-member>] <reply-address> --reason <text>
📘 syntax: DistroAgentsSession.fn.sh --wait-session-channel [--team-member <team-member>] [--to-@me] [--to-@here] [--to-@any] [--wait-timeout <seconds>]
📘 syntax: DistroAgentsSession.fn.sh --get-dispatch-text [--team-member <team-member>]
📘 syntax: DistroAgentsSession.fn.sh --get-uninvited-participants [--team-member <team-member>]
📘 syntax: DistroAgentsSession.fn.sh --get-session-projects [--team-member <team-member>]
📘 syntax: DistroAgentsSession.fn.sh --get-session-project-info [--team-member <team-member>] <lookup>
📘 syntax: DistroAgentsSession.fn.sh --add-session-projects [--team-member <team-member>] <project selector words...>
📘 syntax: DistroAgentsSession.fn.sh --add-session-products [--team-member <team-member>] <ids, comma list>
📘 syntax: DistroAgentsSession.fn.sh --update-routine-state [--team-member <team-member>] [--document <note>] [--header:upsert:<name>:<value>]... [--header:remove:<name>]... [--edit-patch-from-stdin|--from-file <path>]
📘 syntax: DistroAgentsSession.fn.sh --state-line [--team-member <team-member>] <text...>
📘 syntax: DistroAgentsSession.fn.sh --executor-checkpoint-push [--team-member <team-member>] [<name>]
📘 syntax: DistroAgentsSession.fn.sh --executor-checkpoint-rewind [--team-member <team-member>] [<name>] [--from-stdin]
📘 syntax: DistroAgentsSession.fn.sh --executor-checkpoint-exit [--team-member <team-member>]
📘 syntax: DistroAgentsSession.fn.sh --idle-wait [--team-member <team-member>] [--wait-timeout <seconds>] [--checklist-pending-count <n>]
📘 syntax: DistroAgentsSession.fn.sh --session-floor-remove [--team-member <team-member>] <seconds>
📘 syntax: DistroAgentsSession.fn.sh --session-git-clone [--team-member <team-member>] <source-tree> [<clone-name>]
📘 syntax: DistroAgentsSession.fn.sh --set-session-topic [--team-member <team-member>] <text...>
📘 syntax: DistroAgentsSession.fn.sh --set-session-chapter [--team-member <team-member>] <text...>
📘 syntax: DistroAgentsSession.fn.sh --routine-stack [--team-member <team-member>] (--push <routine>|--replace <routine>|--rewind|--return|--return-to <frame>) [--reason <text>] [--by chair|routine|tool]
📘 syntax: DistroAgentsSession.fn.sh --standing-directives [--team-member <team-member>] [--all]
📘 syntax: DistroAgentsSession.fn.sh --directive-set [--team-member <team-member>] --text <text> --expires-at \"<YYYY-MM-DD HH:MM>\"|none [--id <id>] [--wait <seconds>]
📘 syntax: DistroAgentsSession.fn.sh --directive-end [--team-member <team-member>] --id <id> [--wait <seconds>]
📘 syntax: DistroAgentsSession.fn.sh [--help-syntax [<op>]]
📘 syntax: DistroAgentsSession.fn.sh [--help]

##  Summary:

		Your own session as its run has it: this session's thread and the input
		the run was given, the wait on its channel alone, the routine it runs
		and the checkpoint it returns to, and the two lines that say what it is
		about. Every call is answered about the session the call is made in,
		and names no session of its own.

##  Options:

		--append-transcript [--of-session <session-id>] [--speaker <speaker-name>] [--timestamp <ISO-UTC-date-time>] (--message <verbatim-text>|--from-stdin|--from-file <path>) [--transcript-name <transcript-file-name>] [--create]
			One message added to a session's transcript: the caller's own session
			with no `--of-session`, or another session's as magic-coordinator.
			The speaker and the timestamp are the message's own; `--create` makes a
			transcript that is not there yet.

		--wait-for-input [--wait-default|--wait-continue|--wait-replace|--wait-once|--read-from-sources|--sources-add|--sources-drop|--sources-reset|--unwait <kind>:<target> --wait-session-id <session-id>] [--wait-source <kind>:<target>]... [--wait-timeout <seconds>]
			Waits for new input and brings it, whole: the floor's own forms, the
			sources, the filters, the reactions and the bound. `--wait-list-sources`
			prints the sources the call would wait on and exits.

		--get-routine-text <routine-selector>
			The text of a routine as its run reads it: the routine's file with the
			routine of its kind mixed in, Opening steps, Steps and Closure steps in
			the order the kind sets. The selector is a routine's file name or part
			of one, exactly one file.

		--routine-run-inline <routine-selector>
			Runs one routine inline in this session, like a call: the routine's
			steps without its front matter and Maintainer Notes, the Opening and
			Closure steps of `magic-team.inline.routine`, and the result of its own
			input scan run now.

		--get-session-channel-id
			The channel id of the session, the one the session-current alias names:
			its thread, `<channel>:<ts>`, or `printback:<session>` for a printback
			session. Takes no argument.

		--post-session-channel [--address-to <team-member>]... [--identity-bot] (<text...>|--from-stdin)
			A post to the session's thread and to nowhere else: the team's Slack
			send as the calling member, with no target, so the first word is text.

		--post-tier-message [--address-to <team-member>]... --from-stdin
			The detour of one private part: the body on stdin goes to the bot's direct
			conversation with the owner first, and the session thread it came from
			then gets a one-line pointer, never the body. The body is kept out of the
			session chat file. A session on the `public` tier refuses, naming the
			contacts route, and a session that records no tier refuses.

		--get-session-thread [--own]
			The session thread read from the session chat file, all of it, or with
			`--own` the caller's own traffic. No network call.

		--wait-session-channel [--to-@me] [--to-@here] [--to-@any] [--wait-timeout <seconds>]
			Waits on the session channel alone, read by the caller's own floor
			pointer. The three `--to-` forms combine as a union; the timeout is the
			bound, and with none the call returns on an arrival.

		--get-dispatch-text
			The dispatch of the session as the run was given it, from its own
			input folder: `dispatch.md`, the board item's copy and
			`input-scan.md`, each a section, mixed in that order.

		--get-uninvited-participants
			The participants the session's record names that have no run in the
			session yet, one a line: the default list the executor invites from.
			Any member may be invited all the same.

		--settle-pending-reply <pending-id> --reason <text> [--withdraw]
			Closes a question that was settled elsewhere, so it stops waiting for an answer,
			and says why. `--withdraw` closes it with no verdict at all.

		--dismiss-owed-reply [--team-member <team-member>] <reply-address> --reason <text>
			Closes an owed reply with a reason and no send, for a message that needs no
			answer. Its line leaves the member's owed store, and the reason is kept beside
			it in <member>.dismissed.

		--update-routine-state [--document <note>] [--header:upsert:<name>:<value>]... [--header:remove:<name>]... [--edit-patch-from-stdin|--from-file <path>]
			The update of the locked document of the session's routine. The session
			knows the routine and the document the spawner locked, so the call needs
			neither, and any participant of a locked session may make it. `--document`
			is optional: where given it is the bare filename of the locked note, and
			the namespaced form is refused. The lock-owned fields stay as the
			spawner set them, and the update is committed before it returns.
			With no mode named, the whole record is read from standard input and
			replaces the stored one. A JSON array given as a whole record, there or
			by --from-file, is refused: a patch goes with --edit-patch-from-stdin.

		--state-line <text...>
			One dated list line added at the end of the body of the state note the
			session's routine locked. It is written as `--update-routine-state`
			writes, so the lock fields and the earlier lines stay. Refused, with
			nothing written, for an empty text, a text with a line break, and a
			session that runs no routine with a state note.

		--executor-checkpoint-push [<name>]
		--executor-checkpoint-rewind [<name>] [--from-stdin]
		--executor-checkpoint-exit
			The executor's checkpoints: a snapshot of the run's conversation, a
			return to one, and the end of both. They write a request the harness of
			the run reads at the end of the round; a native client's run, or a
			routine that does not allow them, takes no checkpoint and says so.

		--idle-wait [--wait-timeout <seconds>] [--checklist-pending-count <n>]
			Waits for new input and, on an arrival, returns to the run's checkpoint
			with it as the next input. A native client's run, or a session with
			several participants, waits on nothing: a notice says so and Wait is the
			way to wait there.

		--session-floor-remove <seconds>
			The explicit timed removal of the run's delivery floor: after the given
			seconds the session channel is read from the start again.

		--session-git-clone <source-tree> [<clone-name>]
			The member's git clone of a source tree, made in the output folder of its
			sandbox as `output/<clone-name>` (the tree's own folder name by default).
			The one line printed is its path. Git that writes runs in this clone, never
			in the source tree. The clone can never push to its source tree: its push
			address is one no push reaches. Its fetch address is the source tree, and
			it commits as the member. It holds committed work only: what the source
			tree has changed and not committed is not in it. It is listed in
			`output/copies.manifest`, so the sandbox close removes it: save the work to
			keep as a `.patch`, `.diff` or `.md` file in `output/` before then. A call
			for a name already taken by a clone of the same tree returns that clone as
			it is; for a name taken by anything else it is refused. A tree that is no
			source tree is refused: git runs there as it is. A real remote is reached
			only by the member adding it, under a permission set.

		--get-session-projects
			The project ids this call's session registered, one a line, in first-seen
			order. The session's registered selector words are read whole from its own
			folder and rebuilt through the project selector. A session with no
			registration prints nothing and returns 0. Refused, nothing printed, from
			a call of no member's session or no session, and with any word after the
			operation.

		--get-session-project-info <lookup>
			What the distro prints for the projects this call's session registered. The lookup is one
			of names, declares, provides, merged-provides, keywords, merged-keywords, required,
			affected or sequence. A session with no registration prints nothing and returns 0. The
			registration is never changed. The tool ThisSession takes it as the operation
			`get-session-project-info`, with the lookup in the parameter `message`.

		--add-session-projects <project selector words...>
			Appends the given project selector words to the calling session's own
			registration, unchanged, and adds them as the project scope of its record,
			so `--product-sessions` lists the session. The words are those of
			ListDistroProjects; a value-taking word takes its value as the next word.
			A word or a value that holds a newline or a carriage return is refused.
			The session's own registration is what `--get-session-projects` rebuilds.
			The member must hold Read on every project folder the words select. Where one
			is not held, nothing is registered. The error line carries a REFUSAL-ID and the
			request that lifts it. A registration puts the duty note chapter first in
			`CLAUDE.md` and `AGENTS.md` of each selected project.

		--add-session-products <ids, comma list>
			Adds the given product ids to the calling session's scope record, so
			`--product-sessions` lists the session by them. The ids are lowercase
			letters, digits and hyphens, a comma list with no empty member.

		--set-session-topic <text...>
			The title of the session, what it is about: the title in lists and
			statuses, and the thread's root post edited to match. The authority
			rule's own options decide what a participant's change does.
			A root the bot did not post, such as a person's message, keeps its
			text. The output says so, and the title is set all the same.

		--routine-stack (--push <routine>|--replace <routine>|--rewind|--return|--return-to <frame>) [--reason <text>] [--by chair|routine|tool]
			One move of the calling session's routine stack, the ordered list of
			routines it runs. `push` puts a routine on top and makes it the one in
			force, and the frame under it stays open. `replace` exchanges the routine
			in force for another, and the one it skips ends. `rewind` runs the routine
			in force again, from its first step. `return` goes one frame up, and
			`return-to` goes back to the frame it names, which is a routine file or
			part of one. Every move appends one line to the record, its own key, the
			routine, `by:` and the reason, and posts that line into the session's
			event-track thread. `--by` says where the move came from, `chair` by
			default. A replace needs `--reason`, since it ends a frame early. The
			result names the steps of the routine now in force and the step the run
			starts at: the first step for a rewind, else the first step the caller's
			own CheckList has not closed. Nothing is written on a CheckList. Refused,
			and nothing done, where the routine is not one file of the skillset, or
			where there is no frame below the top to return to.

		--set-session-chapter <text...>
			What the session does now, kept in its own store and announced in the
			session thread, under the same authority as the topic. A run that joins
			the session with a description, or else its own name, also writes it as
			`<member>: <text>`, and replaces only a chapter a join wrote.

		--standing-directives [--all]
			The standing directives in force: open warnings, coordinator notes, the
			human-owner's orders. `--all` includes the ones not in force.

		--directive-set --text <text> --expires-at "<YYYY-MM-DD HH:MM>"|none [--id <id>] [--wait <seconds>]
			An order of the human-owner entered, through the state note's lock,
			as magic-coordinator.

		--directive-end --id <id> [--wait <seconds>]
			An order taken out, as magic-coordinator.

##  Examples:

		# Say what this session is about, then what it does now
		`DistroAgentsSession.fn.sh --set-session-topic Fixing the release build`
		`DistroAgentsSession.fn.sh --set-session-chapter Writing the dispatch`
		# Post into the session thread alone
		`DistroAgentsSession.fn.sh --post-session-channel The build is green again.`
		# Read the thread's own traffic, then wait on the channel alone
		`DistroAgentsSession.fn.sh --get-session-thread --own`
		`DistroAgentsSession.fn.sh --wait-session-channel --to-@me --wait-timeout 300`
		# One routine's text, and the same routine run here
		`DistroAgentsSession.fn.sh --get-routine-text advance`
		`DistroAgentsSession.fn.sh --routine-run-inline advance`
