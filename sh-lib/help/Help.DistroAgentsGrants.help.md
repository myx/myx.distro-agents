📘 syntax: DistroAgentsGrants.fn.sh --pass-permission [--team-member <team-member>] --to <member> --tool <tool> --target <target> --kind once|session|task [--task <item>] [--session-id <id>]
📘 syntax: DistroAgentsGrants.fn.sh --list-permissions [--team-member <team-member>] [--member <member>|--contact <id>] [--session-id <id>]
📘 syntax: DistroAgentsGrants.fn.sh --revoke-permission (<ref>|--contact <id> --tool <tool> --target <target>) [--session-id <id>]

##  Summary:

		the permission registry, its management and its bookkeeping. A bare call prints the
		syntax line of each of the file's operations, --help-syntax prints every form of
		every operation (or of one operation, or of those that a prefix ending in "-"
		begins), and --help prints this manual.

##  Options:

		--list-permissions [--member <member>|--contact <id>] [--session-id <id>]
			The permissions a member holds, one a row. Another member's are magic-coordinator's to list, or the console's.
			With --contact <id> the standing grants of that contact's record, a row each: `contact`, the tool, the target, `-`,
			`<granted by>@<time>` and the UTC stamp where the grant ends, or `none` for one that does not end (one that has
			ended is listed too). --contact stands alone, and the console and magic-coordinator list them.

		--pass-permission --to <member> --tool <tool> --target <target> --kind once|session|task
			Grants one permission to another member and prints its reference. `once` is spent
			by the call it allows, `session` lasts that session, `task` while its board item
			is open.

		--revoke-permission (<ref>|--contact <id> --tool <tool> --target <target>) [--session-id <id>]
			Withdraws a grant, by the reference `--pass-permission` printed.
			With --contact <id> --tool <tool> --target <target> instead of a reference, takes the standing grants of that contact
			for the tool and target, those of every signer, out of its record and prints `REVOKED: contact:<id> <tool> <target>`.

##  Notes:

		The syntax lines above are this command's own; a word given to
		--help-syntax after it prints that operation's line alone.
