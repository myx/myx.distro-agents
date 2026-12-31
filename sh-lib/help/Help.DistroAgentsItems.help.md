📘 syntax: DistroAgentsItems.fn.sh --advance-batch-outcome [--team-member <team-member>] --items:<item-filename>:<outcome>:<execution-receipt>[,<item-filename>:<outcome>:<execution-receipt>]...
📘 syntax: DistroAgentsItems.fn.sh --advance-to-parked [--team-member <team-member>] <item-filename> --from-state:<state> [--header:<upsert|append|remove>:name[:value]]... [--edit-patch-from-stdin|--upsert-from-stdin|--upsert-body:<text>|--edit-script-from-stdin:<py|awk>]
📘 syntax: DistroAgentsItems.fn.sh --advance-to-running [--team-member <team-member>] <item-filename> --from-state:<state> [--header:<upsert|append|remove>:name[:value]]... [--edit-patch-from-stdin|--upsert-from-stdin|--upsert-body:<text>|--edit-script-from-stdin:<py|awk>]
📘 syntax: DistroAgentsItems.fn.sh --create-running [--team-member <team-member>] <item-filename> (--edit-patch-from-stdin|--upsert-from-stdin|--upsert-body:<text>|--edit-script-from-stdin:<py|awk>) [--header:<upsert|append|remove>:name[:value]]...
📘 syntax: DistroAgentsItems.fn.sh --move-to-backlog [--team-member <team-member>] <item-filename> --from-state:<state> [--recheck-in <minutes>[±<jitter-minutes>]] [--header:<upsert|append|remove>:name[:value]]... [--edit-patch-from-stdin|--upsert-from-stdin|--upsert-body:<text>|--edit-script-from-stdin:<py|awk>]
📘 syntax: DistroAgentsItems.fn.sh --move-to-blocked [--team-member <team-member>] <item-filename> --from-state:<state> [--recheck-in <minutes>[±<jitter-minutes>]] [--header:<upsert|append|remove>:name[:value]]... [--edit-patch-from-stdin|--upsert-from-stdin|--upsert-body:<text>|--edit-script-from-stdin:<py|awk>]
📘 syntax: DistroAgentsItems.fn.sh --move-to-parked [--team-member <team-member>] <item-filename> --from-state:<state> [--recheck-in <minutes>[±<jitter-minutes>]] [--header:<upsert|append|remove>:name[:value]]... [--edit-patch-from-stdin|--upsert-from-stdin|--upsert-body:<text>|--edit-script-from-stdin:<py|awk>]
📘 syntax: DistroAgentsItems.fn.sh --move-to-pending [--team-member <team-member>] <item-filename> --from-state:<state> [--recheck-in <minutes>[±<jitter-minutes>]] [--header:<upsert|append|remove>:name[:value]]... [--edit-patch-from-stdin|--upsert-from-stdin|--upsert-body:<text>|--edit-script-from-stdin:<py|awk>]
📘 syntax: DistroAgentsItems.fn.sh --move-to-processed [--team-member <team-member>] <item-filename> --from-state:<state> [--recheck-in <minutes>[±<jitter-minutes>]] [--header:<upsert|append|remove>:name[:value]]... [--edit-patch-from-stdin|--upsert-from-stdin|--upsert-body:<text>|--edit-script-from-stdin:<py|awk>]
📘 syntax: DistroAgentsItems.fn.sh --grooming-create-backlog [--team-member <team-member>] <item-filename> --owner-header-value <value> (--edit-patch-from-stdin|--upsert-from-stdin|--upsert-body:<text>|--edit-script-from-stdin:<py|awk>) [--header:<upsert|append|remove>:name[:value]]...
📘 syntax: DistroAgentsItems.fn.sh --grooming-create-blocked [--team-member <team-member>] <item-filename> --owner-header-value <value> (--edit-patch-from-stdin|--upsert-from-stdin|--upsert-body:<text>|--edit-script-from-stdin:<py|awk>) [--header:<upsert|append|remove>:name[:value]]...
📘 syntax: DistroAgentsItems.fn.sh --grooming-create-pending [--team-member <team-member>] <item-filename> --owner-header-value <value> (--edit-patch-from-stdin|--upsert-from-stdin|--upsert-body:<text>|--edit-script-from-stdin:<py|awk>) [--header:<upsert|append|remove>:name[:value]]...
📘 syntax: DistroAgentsItems.fn.sh --grooming-create-processed [--team-member <team-member>] <item-filename> --owner-header-value <value> (--edit-patch-from-stdin|--upsert-from-stdin|--upsert-body:<text>|--edit-script-from-stdin:<py|awk>) [--header:<upsert|append|remove>:name[:value]]...
📘 syntax: DistroAgentsItems.fn.sh --grooming-create-running [--team-member <team-member>] <item-filename> --owner-header-value <value> (--edit-patch-from-stdin|--upsert-from-stdin|--upsert-body:<text>|--edit-script-from-stdin:<py|awk>) [--header:<upsert|append|remove>:name[:value]]...
📘 syntax: DistroAgentsItems.fn.sh --grooming-to-archived [--team-member <team-member>] <item-filename> --from-state:<state> --owner-header-value <value> [--header:<upsert|append|remove>:name[:value]]... [--edit-patch-from-stdin|--upsert-from-stdin|--upsert-body:<text>|--edit-script-from-stdin:<py|awk>]
📘 syntax: DistroAgentsItems.fn.sh --grooming-to-backlog [--team-member <team-member>] <item-filename> --from-state:<state> --owner-header-value <value> [--header:<upsert|append|remove>:name[:value]]... [--edit-patch-from-stdin|--upsert-from-stdin|--upsert-body:<text>|--edit-script-from-stdin:<py|awk>]
📘 syntax: DistroAgentsItems.fn.sh --grooming-to-blocked [--team-member <team-member>] <item-filename> --from-state:<state> --owner-header-value <value> [--header:<upsert|append|remove>:name[:value]]... [--edit-patch-from-stdin|--upsert-from-stdin|--upsert-body:<text>|--edit-script-from-stdin:<py|awk>]
📘 syntax: DistroAgentsItems.fn.sh --grooming-to-parked [--team-member <team-member>] <item-filename> --from-state:<state> --owner-header-value <value> [--header:<upsert|append|remove>:name[:value]]... [--edit-patch-from-stdin|--upsert-from-stdin|--upsert-body:<text>|--edit-script-from-stdin:<py|awk>]
📘 syntax: DistroAgentsItems.fn.sh --grooming-to-pending [--team-member <team-member>] <item-filename> --from-state:<state> --owner-header-value <value> [--header:<upsert|append|remove>:name[:value]]... [--reason <text>] [--edit-patch-from-stdin|--upsert-from-stdin|--upsert-body:<text>|--edit-script-from-stdin:<py|awk>]
📘 syntax: DistroAgentsItems.fn.sh --grooming-to-processed [--team-member <team-member>] <item-filename> --from-state:<state> --owner-header-value <value> [--header:<upsert|append|remove>:name[:value]]... [--edit-patch-from-stdin|--upsert-from-stdin|--upsert-body:<text>|--edit-script-from-stdin:<py|awk>]
📘 syntax: DistroAgentsItems.fn.sh --grooming-to-retained [--team-member <team-member>] <item-filename> --from-state:<state> --owner-header-value <value> [--header:<upsert|append|remove>:name[:value]]... [--edit-patch-from-stdin|--upsert-from-stdin|--upsert-body:<text>|--edit-script-from-stdin:<py|awk>]
📘 syntax: DistroAgentsItems.fn.sh --grooming-to-running [--team-member <team-member>] <item-filename> --from-state:<state> --owner-header-value <value> [--header:<upsert|append|remove>:name[:value]]... [--edit-patch-from-stdin|--upsert-from-stdin|--upsert-body:<text>|--edit-script-from-stdin:<py|awk>]
📘 syntax: DistroAgentsItems.fn.sh --commit-pending [--team-member <team-member>] [--commit-message <message>] [--no-push]
📘 syntax: DistroAgentsItems.fn.sh --repair-team-data-checkout [--team-member <team-member>] [--keep-merged|--take-remote]
📘 syntax: DistroAgentsItems.fn.sh --get-inbox-item [--team-member <member>] <item-filename> [--include-processed] [--start-line <N> --end-line <N>]
📘 syntax: DistroAgentsItems.fn.sh --list-inbox-items [--team-member <member>] [--of <member>] --type <note|inquiry|reflection> [--include-processed] [--grep <text>]
📘 syntax: DistroAgentsItems.fn.sh --trash-inbox-item [--team-member <member>] <item-filename> [--exclude-incoming]
📘 syntax: DistroAgentsItems.fn.sh --trash-board-item [--team-member <member>] <item-filename> --from-state:<state>
📘 syntax: DistroAgentsItems.fn.sh --mark-inbox-processed [--team-member <team-member>] <item-filename> [--include-processed] [--reason <text>] [--header:<upsert|append|remove>:name[:value]]... [--edit-patch-from-stdin|--upsert-from-stdin|--upsert-body:<text>|--edit-script-from-stdin:<py|awk>]
📘 syntax: DistroAgentsItems.fn.sh --upsert-inbox-note [--team-member <member>] <item-filename> [--from-member <member>] [--include-processed] [--edit-patch-from-stdin|--from-file <path>|--upsert-from-slots]
📘 syntax: DistroAgentsItems.fn.sh --upsert-inbox-reflection [--team-member <member>] <item-filename> [--from-member <member>] [--include-processed] [--edit-patch-from-stdin|--from-file <path>|--upsert-from-slots]
📘 syntax: DistroAgentsItems.fn.sh --get-audit-item [--team-member <team-member>] <document-name> [--start-line <N> --end-line <N>]
📘 syntax: DistroAgentsItems.fn.sh --get-vault-item [--team-member <team-member>] <item-name> [--start-line <N> --end-line <N>]
📘 syntax: DistroAgentsItems.fn.sh --vault-item-list [--team-member <team-member>] <type-word> [--with-title]
📘 syntax: DistroAgentsItems.fn.sh --upsert-vault-item [--team-member <team-member>] <item-name> [--header:<upsert|append|remove>:name[:value]]... [--edit-patch-from-stdin|--from-file <path>|--upsert-from-stdin]
📘 syntax: DistroAgentsItems.fn.sh --upsert-vault-investigation-report [--team-member <team-member>] <item-name> [--edit-patch-from-stdin|--from-file <path>|--upsert-from-stdin]
📘 syntax: DistroAgentsItems.fn.sh --upsert-vault-decision-record [--team-member <team-member>] <item-name> [--edit-patch-from-stdin|--from-file <path>|--upsert-from-stdin]
📘 syntax: DistroAgentsItems.fn.sh --upsert-vault-verbatim-record [--team-member <team-member>] <item-name> [--edit-patch-from-stdin|--from-file <path>|--upsert-from-stdin]
📘 syntax: DistroAgentsItems.fn.sh --upsert-vault-epic-blueprint [--team-member <team-member>] <item-name> [--edit-patch-from-stdin|--from-file <path>|--upsert-from-stdin]
📘 syntax: DistroAgentsItems.fn.sh --upsert-vault-planning [--team-member <team-member>] <item-name> [--edit-patch-from-stdin|--from-file <path>|--upsert-from-stdin]
📘 syntax: DistroAgentsItems.fn.sh --upsert-vault-tracking [--team-member <team-member>] <item-name> [--edit-patch-from-stdin|--from-file <path>|--upsert-from-stdin]
📘 syntax: DistroAgentsItems.fn.sh --get-board-item [--team-member <team-member>] <item-name> [--board-state <state>]... [--start-line <N> --end-line <N>]
📘 syntax: DistroAgentsItems.fn.sh --get-my-board-items <team-member>
📘 syntax: DistroAgentsItems.fn.sh --upsert-inbox-inquiry <target-member> <item-filename> [--from-member <member>] [--include-processed] [--from-reflection <reflection-file>] [--from-comment <service>:<page-or-file>:<comment-id>] [--reply] [--from-file <path>|--upsert-from-slots]
📘 syntax: DistroAgentsItems.fn.sh --answer-inbox-inquiry [--team-member <member>] <item-filename> (--text <words>|--from-file <path>)
📘 syntax: DistroAgentsItems.fn.sh --request-review [--team-member <team-member>] <item-filename> --reason <text>
📘 syntax: DistroAgentsItems.fn.sh --accept-review [--team-member <team-member>] <item-filename> --claim-checked <text> [--claim-checked <text>]... [--summary <text>]
📘 syntax: DistroAgentsItems.fn.sh --close-review [--team-member <team-member>] <item-filename> --reason <text>
📘 syntax: DistroAgentsItems.fn.sh --return-review [--team-member <team-member>] <item-filename> (--message <text>|--from-stdin)
📘 syntax: DistroAgentsItems.fn.sh --reject-review [--team-member <team-member>] <item-filename> (--message <text>|--from-stdin)
📘 syntax: DistroAgentsItems.fn.sh --follow-up-review [--team-member <team-member>] <item-filename> <new-item-name> (--message <text>|--from-stdin)
📘 syntax: DistroAgentsItems.fn.sh --record-review-read [--team-member <team-member>] <item-filename> --read <conventions|code>

##  Summary:

		the items of the team's stores: board, inbox, audit and vault. A bare call prints
		the syntax line of each of the file's operations, --help-syntax prints every form
		of every operation (or of one operation, or of those that a prefix ending in "-"
		begins), and --help prints this manual.

		In the mode `rig-client` the reads `--get-board-item`, `--get-my-board-items`, `--list-inbox-items`,
		`--get-inbox-item`, `--vault-item-list`, `--get-vault-item` and `--get-audit-item` are made on the team rig named by
		`MDAT_RIG_URL`, through the link, and not on this workspace's own team data. The rig answers as the
		member the call names where the contact may act as it, else as its own reading member. A refusal
		is `REFUSED <code>` on standard error with return code 125, and a sentence says what to do. The write
		`--upsert-inbox-inquiry <member> <item-filename> --from-file <path>` is relayed the same way: the file's title and
		body are sent, and the rig writes the inquiry itself, as the member the call acts as, with the channel id
		`rig:<client-id>`. The write `--grooming-create-backlog <item-filename> --owner-header-value <value> --upsert-from-stdin`
		is relayed too: the rig writes the task into the backlog, owned by the contact the key proved.

		The body of a write, in every operation below that takes one, comes in one of these forms:
		- `--upsert-from-stdin` or `--from-file <path>`: the whole item, frontmatter and
		  body, which replaces the stored one.
		- `--edit-patch-from-stdin`: a JSON array of `{"old": <text>, "new": <text>,
		  "replace_all": <bool, default false>}` patches on stdin, applied in order as exact
		  literal match-and-replace on the stored item. The rest of the item stays as it is.
		  An `old` that is not found refuses the write, and so does one found more than once
		  without `"replace_all": true`. A refused patch writes nothing.
		- `--upsert-body:<text>`, where an operation lists it: the whole item as an argument,
		  taken as `--upsert-from-stdin` takes it on stdin.

##  Options:

		--move-to-backlog <item-filename> --from-state:<state> [--recheck-in <minutes>[±<jitter-minutes>]] [--header:<upsert|append|remove>:name[:value]]...
		--move-to-blocked <item-filename> --from-state:<state> [--recheck-in <minutes>[±<jitter-minutes>]] [--header:<upsert|append|remove>:name[:value]]...
		--move-to-parked <item-filename> --from-state:<state> [--recheck-in <minutes>[±<jitter-minutes>]] [--header:<upsert|append|remove>:name[:value]]...
		--move-to-pending <item-filename> --from-state:<state> [--recheck-in <minutes>[±<jitter-minutes>]] [--header:<upsert|append|remove>:name[:value]]...
			Moves one board item out of the state `--from-state` names and into that one,
			writing the header edits given, and refuses where the item is not there now.

		--move-to-processed <item-filename> --from-state:<state> [--recheck-in <minutes>[±<jitter-minutes>]] [--header:<upsert|append|remove>:name[:value]]...
			The same move into processed, with its receipt and `processed-at` stamps, and it
			releases the item's spawned child as it goes.

		--recheck-in <minutes>[±<jitter-minutes>] (with any --move-to-* operation)
			Writes `recheck-date` as now plus those minutes, moved by a random whole number
			of minutes within ±<jitter-minutes> when given, in the same move. A
			`--header:upsert:recheck-date:<value>` given beside it wins. A same-state move
			is allowed, so a due recheck-date can be pushed without moving the item.

		--create-running <item-filename> (--edit-patch-from-stdin|--upsert-from-stdin|--upsert-body:<text>|--edit-script-from-stdin:<py|awk>)
			Writes a new board item straight into running/, its body from stdin by one of the
			three edit forms.

		--advance-to-running <item-filename> --from-state:<state> [--header:<upsert|append|remove>:name[:value]]...
		--advance-to-parked <item-filename> --from-state:<state> [--header:<upsert|append|remove>:name[:value]]...
			The advance routine's own moves into running and into parked: the same guarded
			move, taken where the round has finished with the item.

		--advance-batch-outcome --items:<item-filename>:<outcome>:<execution-receipt>[,...]
			Records one outcome and one execution receipt for each item named, and moves
			each on, in a single call.

		--commit-pending [--commit-message <message>] [--no-push]
			Commits the team-data checkout's pending work, and pushes it unless `--no-push`
			says not to.

		--repair-team-data-checkout [--keep-merged|--take-remote]
			Repairs the team-data checkout that diverged from origin: trial-merges, applies
			the mode, moves the flat inbox items by their processed stamp, and pushes.
			`--keep-merged` keeps every local commit, merged with origin.
			`--take-remote` keeps every local commit reachable at a
			`team-data-checkout-set-aside-*` ref, and takes the remote.

		--grooming-create-backlog <item-filename> --owner-header-value <value> (...edit...)
		--grooming-create-blocked <item-filename> --owner-header-value <value> (...edit...)
		--grooming-create-pending <item-filename> --owner-header-value <value> (...edit...)
		--grooming-create-processed <item-filename> --owner-header-value <value> (...edit...)
		--grooming-create-running <item-filename> --owner-header-value <value> (...edit...)
			Creates a board item in that state, carrying the owner header the grooming
			routine must give it.

		--grooming-to-archived <item-filename> --from-state:<state> --owner-header-value <value> (...)
		--grooming-to-backlog <item-filename> --from-state:<state> --owner-header-value <value> (...)
		--grooming-to-blocked <item-filename> --from-state:<state> --owner-header-value <value> (...)
		--grooming-to-parked <item-filename> --from-state:<state> --owner-header-value <value> (...)
		--grooming-to-pending <item-filename> --from-state:<state> --owner-header-value <value> (...)
		--grooming-to-processed <item-filename> --from-state:<state> --owner-header-value <value> (...)
		--grooming-to-retained <item-filename> --from-state:<state> --owner-header-value <value> (...)
		--grooming-to-running <item-filename> --from-state:<state> --owner-header-value <value> (...)
			Moves one board item into that state from the one it must be in, with the owner
			header the grooming routine must give it.
			`--grooming-to-pending` from another state records the item's record on the item,
			as `approved-record`. A later approval of the same item is refused, with a
			CORRECTION and nothing moved, where a run was started since and the record is the
			same. `--reason <text>` gives that repeat once, as a line of the item's Decisions.

		--get-board-item <item-name> [--board-state <state>]... [--start-line <N> --end-line <N>]
			Finds one board item by its name, in the states named or in every state, and
			prints it, or the lines of it named.

		--get-my-board-items <team-member>
			The board items the member can act on now, as its duty's scan lists them: the
			same collection, so a member and its duty never disagree. Read only; blocked and
			review items are not in it.

		--get-inbox-item <item-filename> [--include-processed] [--start-line <N> --end-line <N>]
			Prints one inbox item, an item still wanted, or with `--include-processed` a
			processed one too, or the lines of it named.

		--get-audit-item <document-name> [--start-line <N> --end-line <N>]
			Prints one audit document, or the lines of it named.

		--get-vault-item <item-name> [--start-line <N> --end-line <N>]
			Prints one vault item, or the lines of it named. A vault item is a file with an
			extension, since the vault holds many kinds of file: a name given with none is the
			Markdown document of that name, `.md`, here and on every vault write.

		--vault-item-list <type-word> [--with-title]
			Lists the vault documents of one registered type word. A refused word names all
			six registered words. One TAB-separated row per document: `<name> <type> <status>
			<done> <total> <point-count> [<point>...]`. <status> is the document's status, or
			`unknown` where it has none. For `epic-blueprint`, <done> is its `## Done` lines,
			<total> adds its open numbered items, and each point is one feature with open items
			as `<id> - <title> (<n> open)`. For `planning`, <done> is its `## Done` lines,
			<total> adds its open `Q<n>` questions, and each point is one such question. For
			`tracking`, <done> and <total> are `-`, and each point is one step of `## Next`.
			Other types carry no points. <point-count> is the number of points that follow.
			With `--with-title` the first heading of the document stands after them.

		--upsert-vault-item <item-name> [--header:<upsert|append|remove>:name[:value]]... [--edit-patch-from-stdin|--from-file <path>|--upsert-from-stdin]
			Writes a vault document, creating it or overwriting it whole. It refuses a name that
			starts with the type word of a vault contract (`investigation`, `adr`, `verbatim-record`,
			`epic-blueprint`): that name belongs to the typed write below.

		--upsert-vault-investigation-report <item-name> [--edit-patch-from-stdin|--from-file <path>|--upsert-from-stdin]
		--upsert-vault-decision-record <item-name> [--edit-patch-from-stdin|--from-file <path>|--upsert-from-stdin]
		--upsert-vault-verbatim-record <item-name> [--edit-patch-from-stdin|--from-file <path>|--upsert-from-stdin]
		--upsert-vault-epic-blueprint <item-name> [--edit-patch-from-stdin|--from-file <path>|--upsert-from-stdin]
		--upsert-vault-planning <item-name> [--edit-patch-from-stdin|--from-file <path>|--upsert-from-stdin]
		--upsert-vault-tracking <item-name> [--edit-patch-from-stdin|--from-file <path>|--upsert-from-stdin]
			Writes a vault document of one contract: `investigation-*` (vault-item.investigation-report),
			`adr-*` (vault-item.decision-record), `verbatim-record-*` (vault-item.verbatim-record),
			`epic-blueprint-*` (vault-item.epic-blueprint), `planning-*` (vault-item.planning) or
			`tracking-*` (vault-item.tracking). The name must
			start with that contract's type word. A new document gets `type`, `from`, `date` and
			`document-contract` where it names none. The document is checked against its contract, and
			a fault the contract refuses on stops the write.

		--upsert-inbox-note <item-filename> [--from-member <member>] [--edit-patch-from-stdin|--from-file <path>|--upsert-from-slots]
			Writes a note into a member's own inbox, creating it or overwriting it.

		--upsert-inbox-reflection <item-filename> [--from-member <member>] [--edit-patch-from-stdin|--from-file <path>|--upsert-from-slots]
			The same for a reflection: what was learned, and why it is worth keeping.

		--upsert-inbox-inquiry <target-member> <item-filename> [--from-member <member>] [--from-file <path>|--upsert-from-slots] [--from-comment <service>:<page-or-file>:<comment-id>] [--reply]
			One inquiry, one place: <member> is magic-coordinator by default. A target alias names the kind: @coordinator (also
			@all, @team, @grooming), @retro @docs @conventions (librarian), @design, @ops, @tests, @code, @ui. Several targets,
			comma-separated, go to the coordinator as one inquiry. A member is written to directly only by the coordinator, as
			the librarian or a domain owner (keeper-*, partner-*, client-*), or as the reply to its inquiry of the last day;
			any other goes to the coordinator, and the call says so.
			Where the addressee is a member the schedule starts no duty for, the item is filed as routed and the call says so in a line: a member on
			vacation is disabled in this workspace and its domain is not worked here; a member that is not standing (a partner or client) is tasked or
			invited when needed, and from the coordinator the line names how it is started for the item.
			Files an inquiry into another member's inbox: a question that needs an answer, or
			a piece of work handed over. `--reply` asks for a note with the outcome.

		--answer-inbox-inquiry <item-filename> (--text <words>|--from-file <path>)
			Answers one open inquiry of your own inbox in one act: writes the answer as one new inquiry into the
			inbox of the member the inquiry is from, and marks the inquiry processed. The answer is headed
			`# Answer: <the inquiry's title>` and its `references` header names the inquiry. The inquiry's own
			`references` header names the answer. The answer's name is built from the inquiry's name, so answering
			the same item again rewrites the one answer. An answer never asks for a reply, and `--reply` is refused.
			Where the inquiry asked for a reply, the answer is that reply and no second note is filed. A note, a
			processed item or a name that is not there is refused, and nothing is written.

		--mark-inbox-processed <item-filename> [--include-processed] [--reason <text>] [--header:<upsert|append|remove>:name[:value]]...
			Handles one inbox item: stamps `processed-at`, moves it from `incoming/` into
			`processed/`, and writes the header edits given. An open inquiry-* is marked only where it is
			answered (its `references` header names the answer `--answer-inbox-inquiry` wrote), or where a board
			item names it, in `references`, `follows-up`, `groomed-from`, `from` or its body, or with `--reason`.
			`--reason` takes one line, kept on the inquiry in its `status` header, and a route to another member is
			closed with it, naming the member and the new item. Otherwise nothing is moved. An inquiry with no work
			in it is trashed with `--trash-inbox-item`. A note and a reflection are marked as they always were.

		--list-inbox-items [--of <member>] --type <note|inquiry|reflection> [--include-processed] [--grep <text>]
			The items of one kind of an inbox, one row each, newest first: <state> <item> <type> <from> <date> <title>.
			An inbox is listed by kind and never every kind at once: a call with no --type is refused. Your own, or
			another member's with --of; processed items too with --include-processed; --grep keeps the items whose name or
			title holds the text. Read several items whole in one BatchTools call of --get-inbox-item entries.

		--trash-inbox-item <item-filename> [--exclude-incoming]
			Discards one inbox item out of the queue, and, unless `--exclude-incoming` says
			otherwise, out of `incoming/` too.

		--trash-board-item <item-filename> --from-state:<state>
			The coordinator's alone: removes one board item that must not stand, such as one
			written under a name with no `.md`. A git store commits the deletion through the
			team-data thread and keeps the item in its history; any other store moves it to
			`trash/`.

		--request-review <item-filename> --reason <text>
			Asks the item's reviewer to settle the handback, saying why the work is ready.

		--accept-review <item-filename> --claim-checked <text> [--claim-checked <text>]... [--summary <text>]
			Accepts the handback as work that is done: the work is taken and the item closes, with
			the summary kept where one is given. Each claim of the handback is one `--claim-checked`
			line, saying what the reviewer read or ran itself for that claim. A call with no
			`--claim-checked` line, or only blank ones, is refused and nothing moves. Each line is kept
			on the item as its own `review: claim-checked: <text>` Decisions line, cut at 300 bytes.
			A claim the reviewer could not check itself is returned with --return-review or sent to a
			verify, and is never accepted. `--claim-checked` belongs to this operation alone.
			AN ACCEPT ALSO NEEDS BOTH OF THE ITEM'S READS ON RECORD: the conventions read and
			the code read, each one `review:` Decisions line. A call missing either is refused,
			and the refusal names the read still owed. A read given before the item's review
			began settles nothing: where the item carries a review cycle, the
			`review-since-epoch` stamp it entered review with, the read must be dated at or
			after it, and after any later return. The human-owner's own accept is exempt: his
			verdict stands above the record.
			Each inquiry the item names, in `references`, `follows-up`,
			`groomed-from`, `from` or its body, is answered to its asker once, with the item's name,
			the state it ended in and its resolution. An inquiry already answered gets no second
			answer, and an answer that cannot be written is said and never stops the close.

		--close-review <item-filename> --reason <text>
			Closes the record of an item whose work is not accepted: a run that ended, was dismissed
			or failed with no handback, a duplicate, or one round of work whose tracked task stays
			open. The item moves where an accept moves it, and the child is dismissed as an accept
			dismisses it, but its Decisions line reads `verdict: closed: <reason>`, never accepted.
			It marks no epic step and no tracked task done. A call with no `--reason`, or a blank
			one, is refused and nothing moves. Work that is done is accepted with --accept-review.

		--return-review <item-filename> (--message <text>|--from-stdin)
			Returns the work to the member that made it, with the reason given, and the
			session goes on from there.

		--reject-review <item-filename> (--message <text>|--from-stdin)
			Rejects the work: it is not taken. The item goes back to `board-pending`,
			with `status: review-rejected`, to be done again. Work that is not to be
			done again is closed with --close-review and its reason.

		--follow-up-review <item-filename> <new-item-name> (--message <text>|--from-stdin)
			Accepts the work and files a follow-up item under that name, its text from the
			message given, or from stdin.

		--record-review-read <item-filename> --read <conventions|code>
			Records one read of a handback, as one `review:` Decisions line reading
			`<read>: <member>:<session-id>` with its UTC stamp. The item stands in review, so
			the read belongs to the cycle the accept then reads. `conventions` is the writing
			conventions read, owned by magic-librarian, and `code` is the change read against
			magic-tester/reference/code-review.md. The reading member is the item's reviewer or
			a party to it.

##  Notes:

		The syntax lines above are this command's own; a word given to
		--help-syntax after it prints that operation's line alone.

		`--team-member <member>` goes directly after the operation, ahead of any
		item name, as the syntax lines print it. Put after the item name it is
		refused as an invalid option.
