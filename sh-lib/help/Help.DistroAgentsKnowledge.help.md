📘 syntax: DistroAgentsKnowledge.fn.sh --member-help [--team-member <team-member>]
📘 syntax: DistroAgentsKnowledge.fn.sh --get-path-history [--since <YYYY-MM-DD>] [--until <YYYY-MM-DD>] [--limit <n>] <path>...
📘 syntax: DistroAgentsKnowledge.fn.sh --get-roster [--team-member <team-member>]
📘 syntax: DistroAgentsKnowledge.fn.sh --list-places
📘 syntax: DistroAgentsKnowledge.fn.sh --get-place-path <name>[/<relative>]
📘 syntax: DistroAgentsKnowledge.fn.sh --list-namespaces [<namespace>]
📘 syntax: DistroAgentsKnowledge.fn.sh --local-models-list
📘 syntax: DistroAgentsKnowledge.fn.sh --magic-section-upsert <MAGIC.md path> --section <heading> (--text <text>|--from-stdin)
📘 syntax: DistroAgentsKnowledge.fn.sh [--mdat-output-format json] [<project selector: --select-*|--filter-*|--remove-*>] (--add-source-docs|--add-board-items|--add-vault-items|--add-inbox-items)... (--query-keyword <text>|--query-pattern <regex>|--query-glob <glob>|--query-open-and|--query-open-or|--query-close)...
📘 syntax: DistroAgentsKnowledge.fn.sh --add-source-docs [<project selector: --select-*|--filter-*|--remove-*>] (--query-keyword <text>|--query-pattern <regex>|--query-glob <glob>|--query-open-and|--query-open-or|--query-close)...
📘 syntax: DistroAgentsKnowledge.fn.sh [--help-syntax [<op>]]
📘 syntax: DistroAgentsKnowledge.fn.sh [--help]

##  Summary:

		The lookup over what the team has written, and the registries read. A
		lookup call adds the sources to read, one store each: `--add-source-docs`
		and its three siblings, over the projects selected. It adds the terms to
		answer by with `--query-keyword` and its siblings. Its result is the
		sections that answer, each with its source. The registry operations read
		the projects, the places, the namespaces and the members, and one
		member's own help.

##  Options:

		[--mdat-output-format json] [<project selector: --select-*|--filter-*|--remove-*>] (--add-source-docs|--add-board-items|--add-vault-items|--add-inbox-items)... (--query-keyword <text>|--query-pattern <regex>|--query-glob <glob>|--query-open-and|--query-open-or|--query-close)...
			The query. Each `--add-` option adds a store to read, and only what is
			added is read: the docs of the selected projects with their LanceDB store,
			the board items, the vault, the acting member's own inbox. The selector is
			the one ListDistroProjects takes, and none given is every project of the
			workspace. The terms are answered by section: keyword, pattern and glob
			lines, and groups opened with `--query-open-and` or `--query-open-or` and
			closed with `--query-close`. Markdown by default, or JSON under
			`--mdat-output-format json` before the first word.

		--get-path-history [--since <YYYY-MM-DD>] [--until <YYYY-MM-DD>] [--limit <n>] <path>...
			The commits that touched the paths named, a row each.

		--get-place-path <name>[/<relative>]
			Where a registered place stands on this machine.

		--list-namespaces [<namespace>]
		--list-places
			The registries read: the namespaces, one or all, and every place with its
			path.

		--local-models-list
			Prints the models the local server really has installed (the
			`local` CLI service, AgentsLocalHarness.sh --list-models), one
			per line, TAB-separated: model, machine profile (1 a normal
			CPU with constrained or shared RAM, 2 a dedicated or bigger
			CPU with more RAM, 3 the GPU machine, - where the name carries
			no size), context window, output budget and the form of the
			effort none of its family; a model of no known family has -
			in the last three. Reads only, and sends the credential the
			`local` leg declares. Where no model is listed, the call exits
			1 with nothing on stdout and one error line on stderr. That
			line names the cause: a credential the server did not accept,
			another HTTP status, or no answer in time. It also names an
			unreachable server, an answer naming no model, and any other
			curl failure. That last one carries curl's own rc, with 52 for
			an answer that closed unread. Takes no arguments.

		--magic-section-upsert <MAGIC.md path> --section <heading> (--text <text>|--from-stdin)
			The one write to a MAGIC.md: the body of the `## <heading>` section
			becomes the text given, or the section is added at the end where the
			file has none. The path names a MAGIC.md that stands and is no link;
			a missing one in a folder holding project.inf is created with the
			standard title and intro.
			The body carries no `# ` or `## ` line: one section is written at a
			time, never the file. The file's first `# ` line is its title, never a
			section. A later `# <heading>` named here is a stray, written as the
			`## ` section it should be. Prints `MAGIC-SECTION: updated|added
			<heading> in <path>`. A refusal says why and writes nothing.

		--get-roster [--team-member <team-member>]
			The team's roster, a row each, as the tooling holds it.

		--member-help [--team-member <team-member>]
			One member's own operation group, as its duty instructions declare it,
			and the operations the floor under every member gives it.

##  Examples:

		# Ask the team's own docs what they say about one operation
		`DistroAgentsKnowledge.fn.sh --add-source-docs --select-all --query-keyword help-syntax`
		# The same, over the board and the vault, as JSON
		`DistroAgentsKnowledge.fn.sh --mdat-output-format json --add-board-items --add-vault-items --query-pattern 'permission|grant'`
		# A group: one term or the other, then a second term that must hold too
		`DistroAgentsKnowledge.fn.sh --add-source-docs --query-open-or --query-keyword "spawn" --query-keyword "dispatch" --query-close --query-keyword "routine"`
		# The registries, and one member's own help
		`DistroAgentsKnowledge.fn.sh --list-places`
		`DistroAgentsKnowledge.fn.sh --get-place-path myx.distro-agents`
		`DistroAgentsKnowledge.fn.sh --member-help --team-member keeper-myx`
