📘 syntax: DistroAgentsContacts.fn.sh --send-contact-digest [--team-member <team-member>] [<origin team-member>] (--resolved|--needs-ruling) <text...>
📘 syntax: DistroAgentsContacts.fn.sh --collect-contact [--team-member <team-member>] --id <slug> [--name <text>] [--organisation <slug>] [--role <text>] [--relationship <text>] [--how-to-meet <text>] [--language <word>] [--owner yes|no] [--tier tier-moot|tier-contact|tier-client|tier-admin|tier-owner] [--scope-tier <scope>=<tier>]... [--slack <team>:<id>]... [--slack-handle <team>:@<handle>]... [--slack-conversation <team>:<id>]... [--email <address>]... [--drop <coordinate>]... [--note <text>] [--correct]
📘 syntax: DistroAgentsContacts.fn.sh --collect-organisation [--team-member <team-member>] --id <slug> [--name <text>] [--domain <text>] [--note <text>] [--correct]
📘 syntax: DistroAgentsContacts.fn.sh --find-contact [--team-member <team-member>] <value> [--team <scope>] [--reached-by <member>] [--scope <scope>[=<tier>]]
📘 syntax: DistroAgentsContacts.fn.sh --all-contacts [--team-member <team-member>] [--organisation <slug>] [--reached-by <member>] [--scope <scope>[=<tier>]]
📘 syntax: DistroAgentsContacts.fn.sh --all-organisations [--team-member <team-member>]
📘 syntax: DistroAgentsContacts.fn.sh --contact-record [--team-member <team-member>] <id>
📘 syntax: DistroAgentsContacts.fn.sh --contacted-by [--team-member <team-member>] <value> [--team <scope>] [--slack-team <team>]
📘 syntax: DistroAgentsContacts.fn.sh --reach-contact [--team-member <team-member>] <id>
📘 syntax: DistroAgentsContacts.fn.sh --contact-access [--team-member <team-member>] <id> [--tool <tool> --target <target>] [--session-id <id>]
📘 syntax: DistroAgentsContacts.fn.sh --escalate-contact [--team-member <team-member>] <id> --tool <tool> --target <target> --asked <text> [--session-id <id>]
📘 syntax: DistroAgentsContacts.fn.sh --allow-contact [--team-member <team-member>] <id> --session-id <id> --refusal-id <id> --kind session|contact
📘 syntax: DistroAgentsContacts.fn.sh [--help-syntax [<op>]]
📘 syntax: DistroAgentsContacts.fn.sh [--help]

##  Summary:

		The people subsystem: the contacts and the organisations of the team,
		recorded once and filled as they are met, and what a contact asks for and
		holds. A contact is a person or a role outside the team whose record
		says how to reach it and what it may ask for; the access operations
		answer with the permission model's own words.

##  Options:

		--send-contact-digest [<origin team-member>] (--resolved|--needs-ruling) <text...>
			One digest of the contacts' open questions into the contacts' channel,
			said as resolved or as needing the human-owner's ruling.

		--collect-contact --id <slug> [--name <text>] [--organisation <slug>] [--role <text>] [--relationship <text>] [--how-to-meet <text>] [--language <word>] [--owner yes|no] [--tier tier-moot|tier-contact|tier-client|tier-admin|tier-owner] [--scope-tier <scope>=<tier>]... [--slack <team>:<id>]... [--slack-handle <team>:@<handle>]... [--slack-conversation <team>:<id>]... [--email <address>]... [--drop <coordinate>]... [--note <text>] [--correct]
			A contact recorded, or filled where it is recorded already. The calling
			member is added to who holds it. A coordinate is dropped with
			`--drop`, and `--correct` says the record was wrong rather than merely
			incomplete. `--tier` is the human-owner's alone: `tier-moot`,
			`tier-contact`, `tier-client`, `tier-admin` or `tier-owner`, lowest first,
			each including the tiers below it. The old words `ingest`, `basic`,
			`partner` and `recorded` are read as `tier-moot`, `tier-contact`,
			`tier-client` and `tier-admin`. A value that is none of them is refused. A member's `--tier` call writes nothing:
			it asks him once, in his own conversation, naming the contact and the
			tier it proposes, and prints `ASKED <contact> <tier> <ask>`. His word is
			what the record takes, and the action his answer runs is that same call.
			`--scope-tier <scope>=<tier>` gives the contact a tier for one product, as `rmm2=tier-client`, and is
			repeated for more scopes. Where any product is recorded, a new scope must name one (`--collect-product`);
			a scope stored before stays. The whole team is `*`.
			It is the human-owner's to set, as `--tier` is: a member's call
			(one scope a call) writes nothing, asks him once for that scope and prints
			`ASKED <contact> <scope>=<tier> <ask>`; his word, used once, is the scope's
			tier. A contact of an
			organisation, given no tier, holds `tier-contact` at once, without an ask.
			`--contacted-by <value> --team <scope>` reads the tier of that scope.

		--collect-organisation --id <slug> [--name <text>] [--domain <text>] [--note <text>] [--correct]
			An organisation recorded, or filled where it is recorded already.

		--find-contact <value> [--team <scope>] [--reached-by <member>] [--scope <scope>[=<tier>]]
			The contacts a value names, a row each, the last field the contact's scope tiers; rc 1 with none. --scope keeps the contacts holding that scope tier.

		--all-contacts [--organisation <slug>] [--reached-by <member>] [--scope <scope>[=<tier>]]
		--all-organisations
			Every contact, or every organisation, a row each; the contacts narrow to
			one organisation or to those a member reaches.

		--contact-record <id>
			One contact's record, whole.

		--contacted-by <value> [--team <scope>] [--slack-team <team>]
			Being contacted: the sender looked up, its record, what it holds, the
			tier's whole rules and the next step. The rules are the tier the
			record holds for `--team`'s scope, else the record's own `tier:`, and
			every tier below it, and the five tiers as they stand where the record
			sets none. `--slack-team` narrows the lookup to one Slack workspace, as
			`--find-contact` does.

		--reach-contact <id>
			Reaching one contact: its coordinates by channel, how to meet it, and the
			send lines.

		--contact-access <id> [--tool <tool> --target <target>] [--session-id <id>]
			The permission model's answer for a call a contact makes, or, with no
			tool, what the contact holds standing.

		--escalate-contact <id> --tool <tool> --target <target> --asked <text> [--session-id <id>]
			What the contact asks for and holds no access to: the refusal is recorded
			for the contact, and the call that asks the human-owner is printed.

		--allow-contact <id> --session-id <id> --refusal-id <id> --kind session|contact
			A member gives the contact what the member holds: a stub over grant-open,
			signed by the member, for one session or for the contact.

		--collect-rig-client --contact <id> --workspace <text> [--access <text>] [--note <text>]
			The key a rig-client workspace proves itself with, registered for a contact:
			the one `ssh-ed25519` public key line on the standard input, never a word of
			the call. The record `contacts/rig-clients/<client-id>.md` holds its fingerprint,
			the key, `state: active`, the access in words and a log. A contact holds any
			number. The human-owner's alone.

		--revoke-rig-client <client-id> [--note <text>]
			A rig client revoked, its record kept. The human-owner's alone.

		--find-rig-client <fingerprint-or-client-id>
		--all-rig-clients [--contact <id>]
		--rig-client-record <client-id>
			Rows `rig-client <client-id> <contact-id> <state> <fingerprint> <workspace> <tier> <scope-tiers>`,
			the last two the contact's: the one a fingerprint or a client id names, rc 1 with
			none, or every one, or the record whole.

		--rig-client-authorized-keys --rig-name <name> [--fingerprint <fingerprint>]
			The lines of an `authorized_keys` file, or the answer of an `AuthorizedKeysCommand`
			(`%f` is the fingerprint), for the rig clients that are not revoked: `restrict,command="..."`
			and the client's public key. The command starts the rig's helper for the rig name. Nothing is
			printed for a key that is revoked or unknown.

		--rig-client-usage [--contact <id>] [--day <YYYY-MM-DD>]
			What the model proxy has cost, a row for each contact, client, provider and UTC day: `usage`, the contact,
			the client, the provider, the day, the requests, the input tokens and the output tokens. The human-owner
			reads it. The setting `MDAT_RIG_MODEL_DAILY_TOKENS` caps the tokens a contact may have each day.

		--rig-client-offer --client <id> --kind <word> --place <name> --seconds <n> [--answer-seconds <n>]
			The brief on the standard input. The rig offers a rig client to start an agent of that kind in that place of its machine for at
			most that many seconds. The offer is one `offer` message in the client's flow lane; the client decides, and the rig sends `grant`
			only after an `accept` that came within `--answer-seconds` (3600 by default). A refusal or a late answer starts nothing and the
			offer is never sent again. The human-owner's alone, and the contact of the client must hold the `spawn` grant of the rig.
			Prints `RIG-OFFER: <offer id> <client id> <message number>`.

		--rig-client-offers [--client <id>]
			The offers, a row each: the offer id, the client id, the state (`offered`, `accepted`, `granted`, `refused`, `running`,
			`failed`, `ended` or `expired`), the agent kind and the place.

		--rig-client-offer-record <offer-id>
			One offer whole: its fields, then a `state:` line for each state of its log with the time, and, where the agent
			handed back, `handback:` and its text. The human-owner reads it.

		--rig-client-offer-stop <offer-id>
			Tells the rig client to end the agent it started for that offer (and what the agent started). The offer must be
			`granted` or `running`; it then reads `stopping`, and `failed` once the client has sent its answer. Prints
			`RIG-STOP: <offer id>`. The human-owner's alone.

		--collect-product --id <slug> [--name <text>] [--summary <text>] [--confluence <key>]... [--jira <key>]... [--link <url>]... [--doc <vault-item-name>]...
			A product recorded, or changed: `contacts/products/<id>.md`. A product is a keyword with a home: its name and
			summary, its Confluence space keys, Jira project keys, links and documents. It lists no project. A project
			belongs to it by `Declares: magic-team:product:<id>` in its `project.inf`. A contact's tier for it is a
			`--scope-tier <id>=<tier>`. A field that is given replaces the field and the rest stay. A new product needs
			`--name`. The human-owner's alone.

		--find-product <product-id>
		--all-products
			Rows `product <id> <name> <summary> <confluence keys> <jira keys> <links> <docs>`, a TAB between the fields,
			their blanks written `_` and an empty one `-`: the one product, rc 1 with none, or every one.

##  Examples:

		# Record a contact once, then find it by an address it answered from
		`DistroAgentsContacts.fn.sh --collect-contact --id ada --name "Ada Lovelace" --email ada@example.com`
		`DistroAgentsContacts.fn.sh --find-contact ada@example.com`
		# One record, and how to reach it
		`DistroAgentsContacts.fn.sh --contact-record ada`
		`DistroAgentsContacts.fn.sh --reach-contact ada`
		# What it holds standing, then what it asks for and does not hold
		`DistroAgentsContacts.fn.sh --contact-access ada`
		`DistroAgentsContacts.fn.sh --escalate-contact ada --tool Slack --target magic-team --asked "Please post the summary."`
