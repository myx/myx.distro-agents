📘 syntax: DistroAgentsContacts.fn.sh --send-contact-digest [--team-member <team-member>] [<origin team-member>] (--resolved|--needs-ruling) <text...>
📘 syntax: DistroAgentsContacts.fn.sh --collect-contact [--team-member <team-member>] --id <slug> [--name <text>] [--organisation <slug>] [--role <text>] [--relationship <text>] [--how-to-meet <text>] [--language <word>] [--owner yes|no] [--suspended yes|no] [--tier tier-moot|tier-contact|tier-client|tier-admin|tier-owner] [--scope-tier <scope>=<tier>]... [--slack <team>:<id>]... [--slack-handle <team>:@<handle>]... [--slack-conversation <team>:<id>]... [--email <address>]... [--keyword <keyword>]... [--drop-keyword <keyword>]... [--drop <coordinate>]... [--note <text>] [--correct]
📘 syntax: DistroAgentsContacts.fn.sh --collect-organisation [--team-member <team-member>] --id <slug> [--name <text>] [--domain <text>] [--note <text>] [--correct]
📘 syntax: DistroAgentsContacts.fn.sh --find-contact [--team-member <team-member>] <value> [--team <scope>] [--reached-by <member>] [--scope <scope>[=<tier>]]
📘 syntax: DistroAgentsContacts.fn.sh --all-contacts [--team-member <team-member>] [--organisation <slug>] [--reached-by <member>] [--scope <scope>[=<tier>]]
📘 syntax: DistroAgentsContacts.fn.sh --all-organisations [--team-member <team-member>]
📘 syntax: DistroAgentsContacts.fn.sh --contact-record [--team-member <team-member>] <id>
📘 syntax: DistroAgentsContacts.fn.sh --contacted-by [--team-member <team-member>] <value> [--team <scope>] [--slack-team <team>]
📘 syntax: DistroAgentsContacts.fn.sh --reach-contact [--team-member <team-member>] <id>
📘 syntax: DistroAgentsContacts.fn.sh --contact-access [--team-member <team-member>] <id> [--tool <tool> --target <target>] [--session-id <id>]
📘 syntax: DistroAgentsContacts.fn.sh --escalate-contact [--team-member <team-member>] <id> --tool <tool> --target <target> --asked <text> [--session-id <id>]
📘 syntax: DistroAgentsContacts.fn.sh --allow-contact [--team-member <team-member>] <id> --session-id <id> --refusal-id <id> --kind session|contact [--seconds <n>]
📘 syntax: DistroAgentsContacts.fn.sh --extend-contact-grant [--team-member <team-member>] <id> --tool <tool> --target <target> --seconds <n>
📘 syntax: DistroAgentsContacts.fn.sh --collect-rig-client [--team-member <team-member>] --contact <id> --workspace <text> [--access <text>] [--note <text>] < <public key line>
📘 syntax: DistroAgentsContacts.fn.sh --revoke-rig-client [--team-member <team-member>] <client-id> [--note <text>]
📘 syntax: DistroAgentsContacts.fn.sh --find-rig-client [--team-member <team-member>] <fingerprint-or-client-id>
📘 syntax: DistroAgentsContacts.fn.sh --all-rig-clients [--team-member <team-member>] [--contact <id>]
📘 syntax: DistroAgentsContacts.fn.sh --rig-client-record [--team-member <team-member>] <client-id>
📘 syntax: DistroAgentsContacts.fn.sh --rig-client-authorized-keys [--team-member <team-member>] --rig-name <name> [--fingerprint <fingerprint>]
📘 syntax: DistroAgentsContacts.fn.sh --rig-client-usage [--team-member <team-member>] [--contact <id>] [--day <YYYY-MM-DD>]
📘 syntax: DistroAgentsContacts.fn.sh --rig-client-offer [--team-member <team-member>] --client <id> --kind <word> --place <name> --seconds <n> [--answer-seconds <n>]
📘 syntax: DistroAgentsContacts.fn.sh --rig-client-offers [--team-member <team-member>] [--client <id>]
📘 syntax: DistroAgentsContacts.fn.sh --rig-client-sessions [--team-member <team-member>] [--client <id>]
📘 syntax: DistroAgentsContacts.fn.sh --rig-client-offer-record [--team-member <team-member>] <offer-id>
📘 syntax: DistroAgentsContacts.fn.sh --rig-client-offer-stop [--team-member <team-member>] <offer-id>
📘 syntax: DistroAgentsContacts.fn.sh --collect-product [--team-member <team-member>] --id <slug> [--name <text>] [--summary <text>] [--confluence <key>]... [--jira <key>]... [--link <url>]... [--doc <vault-item-name>]...
📘 syntax: DistroAgentsContacts.fn.sh --find-product [--team-member <team-member>] <product-id>
📘 syntax: DistroAgentsContacts.fn.sh --all-products [--team-member <team-member>]
📘 syntax: DistroAgentsContacts.fn.sh --product-cards-refresh [--team-member <team-member>]
📘 syntax: DistroAgentsContacts.fn.sh --product-cards [--team-member <team-member>]
📘 syntax: DistroAgentsContacts.fn.sh --product-card-read [--team-member <team-member>] <product-id> [--projects]
📘 syntax: DistroAgentsContacts.fn.sh --product-card-declares [--team-member <team-member>]
📘 syntax: DistroAgentsContacts.fn.sh --product-sessions [--team-member <team-member>] [--product <product-id>] [--contact <contact-id> [--tier tier-contact|tier-client|tier-admin|tier-owner]] [--map-from-stdin]
📘 syntax: DistroAgentsContacts.fn.sh --product-inbox [--team-member <team-member>] [--product <product-id>] [--contact <contact-id> [--tier tier-contact|tier-client|tier-admin|tier-owner]] [--include-processed]
📘 syntax: DistroAgentsContacts.fn.sh --keyword-holders [--team-member <team-member>] <start>
📘 syntax: DistroAgentsContacts.fn.sh --contact-holders [--team-member <team-member>] <tier> [--item <file>] [<scope word>...]
📘 syntax: DistroAgentsContacts.fn.sh --access-projects [--team-member <team-member>]
📘 syntax: DistroAgentsContacts.fn.sh --access-project-read [--team-member <team-member>] <project>
📘 syntax: DistroAgentsContacts.fn.sh --access-project-approve [--team-member <team-member>] <project> <digest>
📘 syntax: DistroAgentsContacts.fn.sh --access-project-drop [--team-member <team-member>] <project>
📘 syntax: DistroAgentsContacts.fn.sh --product-items [--team-member <team-member>] [--product <id>] [--contact <id> [--tier <tier>]] [--by-text] [--board-state <state>]... [--map-from-stdin]
📘 syntax: DistroAgentsContacts.fn.sh --product-map [--team-member <team-member>]
📘 syntax: DistroAgentsContacts.fn.sh --product-backfill [--team-member <team-member>] [--apply]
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

		--collect-contact --id <slug> [--name <text>] [--organisation <slug>] [--role <text>] [--relationship <text>] [--how-to-meet <text>] [--language <word>] [--owner yes|no] [--suspended yes|no] [--tier tier-moot|tier-contact|tier-client|tier-admin|tier-owner] [--scope-tier <scope>=<tier>]... [--slack <team>:<id>]... [--slack-handle <team>:@<handle>]... [--slack-conversation <team>:<id>]... [--email <address>]... [--keyword <keyword>]... [--drop-keyword <keyword>]... [--drop <coordinate>]... [--note <text>] [--correct]
			A contact recorded, or filled where it is recorded already. The calling
			member is added to who holds it. A coordinate is dropped with
			`--drop`, and `--correct` says the record was wrong rather than merely
			incomplete. `--tier` is the human-owner's, and the team owner's: a contact in its authenticated rig-client session
			that holds `tier-owner` for the team writes it too. The words are `tier-moot`,
			`tier-contact`, `tier-client`, `tier-admin` or `tier-owner`, lowest first,
			each including the tiers below it. A value that is none of them is refused,
			the retired words `ingest`, `basic`, `partner` and `recorded` included. A member's `--tier` call writes nothing:
			it asks him once, in his own conversation, naming the contact and the
			tier it proposes, and prints `ASKED <contact> <tier> <ask>`. His word is
			what the record takes, and the action his answer runs is that same call.
			`--scope-tier <scope>=<tier>` gives the contact a tier for one product, as `rmm2=tier-client`, and is
			repeated for more scopes. Where any product is recorded, a new scope must name one (`--collect-product`);
			a scope stored before stays. The whole team is `*`.
			It is the human-owner's to set, and the owner's of that scope: a contact in its authenticated rig-client session
			that holds `tier-owner` for that scope writes it, any number of contacts, each inside its own scope (its own entry
			for the scope decides, else its team tier). Any other member's call
			(one scope a call) writes nothing, asks him once for that scope and prints
			`ASKED <contact> <scope>=<tier> <ask>`; his word, used once, is the scope's
			tier. A contact of an
			organisation, given no tier, holds `tier-contact` at once, without an ask.
			`--suspended yes` keeps a contact out: it stands at no tier, has no keyword and signs in nowhere. The record
			keeps all of them, and `--suspended no` brings them back. It is set by whoever may change the tier of the
			contact, and refused for the contact with `is-owner: yes`.
			`--contacted-by <value> --team <scope>` reads the tier of that scope.
			`--keyword <keyword>` gives the contact a keyword, as `x:user-id:1007`, and `--drop-keyword` takes one away. One
			that begins with `feature:`, `show:feature:` or `hide:feature:` may end with a `*`, for all that begin so. The
			contacts know no keyword: each service that reads them says which it supports and what each gives. Both are the
			human-owner's, and the team owner's in its authenticated rig-client session. Any other call is refused.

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

		--allow-contact <id> --session-id <id> --refusal-id <id> --kind session|contact [--seconds <n>]
			A member gives the contact what the member holds: a stub over grant-open,
			signed by the member, for one session or for the contact. `--seconds <n>`
			(a whole number from 1 to 999999999, for `--kind contact` only) makes the
			standing grant end <n> seconds from now: its entry in the record carries the
			UTC stamp where it ends, `--list-permissions --contact <id>` shows it, and
			from that time on the grant is not held. A grant given with no
			`--seconds` does not end.

		--extend-contact-grant <id> --tool <tool> --target <target> --seconds <n>
			The end of the contact's standing grant for that tool and target moves to
			<n> seconds from now (the target as `--list-permissions --contact <id>`
			shows it). Only the console and magic-coordinator call it. A grant that
			has ended is held again. Every signer's entry for
			that tool and target that has an end moves, and one dated line of the
			contact's log says so; prints `EXTENDED: contact:<id> <tool> <target> until <stamp>`.
			Refused, rc 1, for a contact not recorded, a tool and target no standing
			grant holds, and a grant that has no end (`--revoke-permission --contact`
			ends it).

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

		--rig-client-sessions [--client <id>]
			The sessions of the rig's clients, a row each, `<remote|local> <session id> <client id> <state> <member> <started at>`, the remote ones
			first, then the local, each by id. A remote one is an offer the rig made (its id the offer id, its state the state of the offer); a local
			one is a session the client announced of its own (`--rig-flow say session`), as it announced it last. The announcement carries no task and
			no brief. The human-owner reads it.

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

		--product-cards-refresh
			The Confluence search of the setting `MDAT_PRODUCT_CARDS_CQL`, run once through `DistroAgentsAtlassian.fn.sh`
			and kept as the cache `.local/agents/products-cards.tsv`. Run it in the workspace whose Atlassian identity
			can read the space. rc 1, and the cache as it was, where the setting is empty, the search fails or it finds no page.
			Prints `PRODUCT-CARDS: <n> pages`.

		--keyword-holders <start>
			The keywords of the contacts that begin with the start, such as `x:user-id:`: a row
			`<keyword> <contact id> <display name>`, a TAB between, by contact id. Nothing is printed where none does.

		--contact-holders <tier> [--item <file>] [<scope word>...]
			The contacts that hold at least that tier (tier-contact, tier-client, tier-admin or tier-owner) at the team or
			at any of the scopes: a row `HOLDER: <contact id> <its highest tier there> <team or the scope word>`, a TAB
			between, by contact id. A scope word is a project id, a product id, a service or a namespace, as the
			`scope-tiers` of a contact names it. Any number of contacts hold at any scope. The one rule: a contact stands, for
			a scope word, at its own entry for that word, even where that is lower than its team tier, else at its team tier,
			else at tier-contact where it belongs to an organisation and has no tier. With `--item` the scope words of
			the board item are added: its projects and the products those declare. It reads only.

		--access-read <contact-id>|role:<id>|tier:<tier> [--role role:<id>|team|product:<id>] [--seen-by <tier>]
			What one contact has, a row each with a TAB between: `tier <team or scope> <tier>`, `held <project> <tier>`,
			`meta <text>`, `role <id> <title>`, `keyword <keyword>` and
			`feature <id> <open|shown|hidden> <project> <title> <purpose>`. The keywords come from the contact itself and from
			the rows that projects declare with `Declares: magic-team:access:<file>`, each row
			`<type>:<id> <title|meta|requires|provides|without> <text or keywords>`. A keyword names a holder in turn, to any
			depth. `role:<id>` gives a role, and `feature:<id>`, `show:feature:<id>` and `hide:feature:<id>` open, show and
			hide a feature, a `*` at the end naming all that begin so. What stands on the contact counts before its roles,
			the most open role before the others, and the default of the project last. A default of `everyone` is open in each
			role until a keyword hides it, and without `--role` a row `hides <-|role:<id>> <feature id>` names where it is not
			open: in the tiers of the contact, or in that role. With `--role` only what that role gives counts, beside what
			stands on the contact. As `role:<id>` each project is held at `tier-contact` at most, and rc is 1 where the contact
			does not hold that role. As `product:<id>`, or several of them in one argument with a space between, no role counts,
			and a project of no such product is held at `-` with its features hidden. As `team` no role counts either, and a
			product held at another tier than that of the team is left out. In place of the contact, `role:<id>` is somebody at
			`tier-contact` who has that role alone, and `tier:<tier>` somebody at that tier with nothing else. With `--seen-by`
			a keyword that this tier may not give is left out, with each role that brings it, and a feature it opens is
			`shown`. It reads only.

		--access-why <contact-id> <keyword>
			The ways one keyword came to a contact: `way <keyword> <projects|directory|rig> <source> <holders>`, and
			`taken <keyword> <layer> <source> <holders>` for each way that a `without` cut, the last holder being the one that
			cut it. For `feature:<id>` every word on that feature is listed, then
			`state <id> <open|shown|hidden> <the deciding word, or default:<tier>> <holders, or the tier held>`. It reads only.

		--access-card <contact-id>
			All of it for one card: each row `way` and `taken` of `--access-why` for every keyword, then the rows of
			`--access-read`, where a feature has after its purpose the deciding word, or default:<tier>, and its holders, or
			the tier held. Last a row `offer <keyword> <kind> <one|many> <title>` for each feature, role and keyword that the
			projects declare. It reads only.

		--access-change <contact-id>|role:<id> give|take <keyword>
			What would be otherwise for a contact once one keyword is given, or taken from its record, a row each:
			`change <feature|role|keyword> <id> <before> <after> <title> <purpose>`. A feature is `open`, `shown` or `hidden`,
			and a role or another keyword that comes along is `held` or `-`. No row where nothing changes, as where the same
			still comes another way. For `role:<id>` it is what changes for somebody who has that role alone, once the
			keyword is in the settings of the rig for it. It reads only, and does not say who may give the keyword.

		--access-giver <keyword>
			The lowest tier that may give one keyword or take it away: `giver <keyword> <tier>`. A project names it for each
			feature, and for each other keyword by a row `keyword <keyword> <kind> <one|many> <giver> <title>`, where a
			keyword that ends in a colon stands for all that begin so. Of a role, or any other holder, it is the highest over
			all it brings. A keyword that no project declares is for tier-owner alone. It reads only.

		--access-holders <keyword>
			Everyone who has one keyword, by whatever way, a row for each way:
			`holder <contact id> <name> <keyword> <projects|directory|rig> <source> <holders>`. A keyword that ends in a
			colon stands for all that begin so, and a feature is had by a `*` that names it too. Who had it cut by a
			`without`, or stands at no tier above tier-moot, is not listed. `--keyword-holders` lists what stands on
			the contacts themselves alone. It reads only.

		--access-projects
			Each limited project that declares access rows or parts, a row each, TAB between: `<project> <state> <digest now>
			<who approved> <date-time>`. A project of `myx/myx.`, and one the setting MDAT_ACCESS_PROJECTS names, is trusted,
			needs no approval and has no row. Every other one is limited, and its access rows and parts count only while
			the state is `approved`. `waiting` was never approved, `changed` was approved with another digest. The digest is
			a sha256 over what it declares, its access files and every file in the folders of its parts, each with its path. A link
			there is not followed: the digest reads `no digest: <why>`, and the project cannot be approved. It reads only.
			The digest covers no file outside the declared access files and the folders of the parts. A script that uses
			such a file can therefore change without a new approval.

		--access-project-read <project>
			What one limited project declares, for its owner to approve, TAB between: first `project` and its row of
			`--access-projects`, then a row each with its mark before it: `new`, not in what was approved, `kept`, or
			`gone`, approved and no longer there. The rows: `feature <id> <default> <giver> <title> <purpose>`,
			`keyword <keyword> <kind> <one or many> <giver> <title>`, `role <id> <title|meta|requires|provides|without>
			<text>`, `part <id> <name> <minimum tier>` and `call <part> <call> <read|write> <tier or feature> <title>`.
			Where all are `kept` and the project is `changed`, its programs changed. A project with no digest gives its
			first row alone. Refused for a trusted or unknown project. It reads only.

		--access-project-approve <project> <digest>
			Approves a limited project for its files as they are now, which the digest of `--access-projects` names. Refused
			for another digest, for a trusted or unknown project, and where a link stands in it. The human-owner’s, and a
			rig client’s that is at tier-owner for the team.

		--access-project-drop <project>
			Takes the approval back. Refused where there is none. Who may run it: as for `--access-project-approve`.

		--product-map
			The product map of the team data, TAB rows: `store products present <count> <count no record has>`,
			`noproduct <count of projects that name no product>`, a `product` row each (id, name, summary, Confluence keys,
			Jira keys, projects, recorded or unrecorded, access, card page id), then `projprod <project> <product>` and
			`prodcontact <product> <contact> <tier>`. Built for each call from the records, the persons, the projects of the
			workspace and the cache of cards. It calls no network.

		--product-items [--product <id>] [--contact <id> [--tier <tier>]] [--by-text] [--board-state <state>]... [--map-from-stdin]
			The board items of the team data with their products and projects, filtered through the product map in one pass
			over the item files: `ITEM: <state>`, the item name, its products, its projects and `yes` where it names a
			project selector, which the filter does not expand, a TAB between. `--product` keeps one product. `--contact`
			keeps the items of the products that contact holds at the tier (tier-client by default) or higher. Both together
			are the two levels, contact then product: the product must be one the contact holds. `--board-state` is repeated
			and defaults to backlog, running, pending, review, blocked and parked. `--by-text` reads the text of each item
			too: a product whose id or name stands in it as a word (case ignored) is a mention, shown in a sixth field and
			counted by the filters. `--map-from-stdin` takes the rows of the map from stdin, as `--product-map`
			prints them, and builds none. It reads only.

		--product-backfill [--apply]
			The products that a project names, a contact holds a tier for or a card describes, and that no record holds.
			Without `--apply`: a row `PROPOSAL: <id> <name> <sources>` each, nothing written. With `--apply`, the human-owner’s
			alone: each recorded with its name and nothing more, a record that is there never touched, so a second run records
			nothing. Prints `PRODUCT-BACKFILL: <count> proposed` or `<count> recorded`.

		--product-sessions [--product <id>] [--contact <id> [--tier <tier>]] [--map-from-stdin]
			The sessions that record a scope, through the product map, in one pass over their spawn records. A session records the
			scope lines of the board item it works on (`mdsc-select-projects`, `mdsc-project-selector`, `item-products`, and the
			earlier `projects` and `products`). A row `SESSION: <status>` TAB `<session id>` TAB `<products or ->` TAB `<projects
			or ->` TAB `<yes where it names a project selector, which is not expanded, else no>`, once for a session of several
			runs. A session with no scope has no row. The records are the ones a kept index names, which a spawn adds its
			record to when the record carries a scope, so a session started before the index has no row. The filters and
			`--map-from-stdin` are those of `--product-items`.

		--product-inbox [--product <id>] [--contact <id> [--tier <tier>]] [--include-processed]
			The inbox items of every member that carry a scope line, through the product map, in one pass. A row `INBOX:
			<incoming|processed>` TAB `<member>/<item>` TAB `<products or ->` TAB `<projects or ->` TAB `<yes|no>`. The processed
			items are read only with `--include-processed`. An inbox item gets the keys when its body opens with them, as it
			does with `type` and `from`. The filters are those of `--product-items`.

		--product-card-declares
			The `Declares: magic-team:product:<id>` lines that the cards propose. Each card of the cache is read once. A row
			`PROPOSAL-DECLARE: <project> <product id> <repository>` for each source project that a card lists by repository and
			that does not declare that card’s product, in cache order, then repository order, then project order. It writes
			nothing: the line belongs in a `project.inf`, a source edit for the owner. The last row is `PRODUCT-CARD-DECLARES:
			<count> proposed, <count> cards failed`. rc 1 with no cache or where a card could not be read.

		--product-cards
			The cache, a row a page, a TAB between the fields: the product id made from the title, the title, the page
			id, the last change, the URL. It calls no network. rc 1 with no cache.

		--product-card-read <product id> [--projects]
			One card, read once from Confluence through `DistroAgentsAtlassian.fn.sh` (its page id is in the cache). The page is
			checked against its contract, `confluence-item.product-card`, first: each fault is a row on standard error, nothing is
			printed and rc 1. Then a row `CARD: <id> <page id> <title>` and, for each table the contract names as data, a row for
			each body row, in page order: `CARD-REPOSITORY: <repository>` TAB `<what it holds>` for the Repositories table and
			`CARD-ASK: <question>` TAB `<whom to ask>` for the Whom to ask table. With `--projects`, a row `CARD-PROJECT:
			<repository> <project id>` follows for each source project of this workspace whose last name segment is that
			repository, or `<repository> -` where there is none. rc 1 with no cache, no card of that id, a failing read or a
			project list that cannot be read. A page is checked before it is saved with
			`DistroAgentsTools.fn.sh --intern-doc-validate confluence-item.product-card --from-stdin`.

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
