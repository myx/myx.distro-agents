# Use

[Back to the README](../README.md)

## Common tasks

Open and reuse a keep-alive workspace console session:

	DistroAgentsTools.fn.sh --console-start
	DistroAgentsTools.fn.sh --console-list
	DistroAgentsTools.fn.sh --console-send <channel> -- <command...>
	DistroAgentsTools.fn.sh --console-stop <channel>

When you send commands into a console channel:

- Send one command per line. A `;`-joined line drops its first command without any error.
- A command that exits non-zero stops the rest of the batch. Send anything that may fail on its own.
- Two sessions on one channel write into one log. Read by line offset to tell them apart.
- A channel belongs to the workspace and the console, not to the caller. Two callers on the same
  workspace and console share one channel, and one can stop the other's session. A
  `channel_not_found`, or a console that dies while another session is active, is this case.

See exactly which operations one member is allowed to run:

	DistroAgentsKnowledge.fn.sh --member-help <member>

## Running the agents console

Started on a terminal, the console opens the manager screen: the team's sessions, questions, members,
settings and help in one terminal screen. Ctrl-X (or Alt-X) leaves it. `--manager` opens it whatever is
configured. A vendor's own CLI starts only where it is named, as `--cli claude-native`; `--cli` with one
of this package's harnesses (`claude`, `copilot`, `grok`, `scaleway`, `deepseek`) opens the manager
screen too.

In the manager screen:

- `Dashboard (Monitor)` begins with `Needs Attention`: the questions to you, the requests, the projects to approve, the work to be accepted, what is blocked or stands still, the failed runs, the answers you have not read and what waits in the tools of projects, each with how many and since when. ENTER on one opens its list. The panels stand below, and `From Tools` holds the panels that the tools bring. Where the panel `Services` says that the schedule or the reader of messages is stopped, key `T` on it starts one.
- `Pending Questions` holds what waits for your answer. For an admin, `Requests` stands there while somebody asks in the Hub of this host for access, for a feature, or for a change of a person that the admins decide together. `y` agrees, `j` refuses and `d` takes a request off. An answer here and one in the Hub are the same answer. `From Tools` stands there while a tool of a project has something waiting, the longest waiting first. ENTER opens it by the call it names, and a tool that could not be read says why.
- `Magic-Team (Agents)` > `Activity` holds the sessions and the runs, what is stuck, and `What I Asked`, your own questions with their answers. `n` there asks the team a new question. While the Hub runs on this host, what you asked its admins for stands there too, with what came of it. `d` takes a request about a person off.
- `Magic-Team (Agents)` > `Team Data` > `Board` holds the planned work by its state, with the text of each item. `n` asks for new work, for a member you wish or for whoever the team chooses. On an open item `o` asks for another order and `d` to take it back. The coordinator decides, and what you asked stands in `What I Asked`.
- `Magic-Team (Agents)` > `Products` and `Contacts` show who and what the work belongs to, with each contact’s tier and keywords. A product shows its keys, how its work stands, its people with the tier each holds for it, and what is stuck in it. On a contact, `v` shows what the person has and how each entry came, `l` what they see in the Hub, as themselves or in one of their working roles, `h` who else has a keyword, `c` changes the details, `s` suspends the person or lets them in again, and `d` removes the access. `n` adds a contact. Each shows its plan first, and an act on an admin waits for the other admins under `Requests`. These need the Hub to run on this host. `Contacts` > `Foreign projects` approves the tools and the access rows of a project.
- `Magic-Team (Agents)` > `Search` takes one line of words, or a question, and finds people, products and sessions, documents, talk and commands, each kind under its own heading. ENTER on a name or on talk opens its own page. What you may not see is left out: the talk is for the owner alone. `Jira and Confluence` looks up the same words once you open it.
- `Magic-Team (Agents)` > `Tools` holds the tools that projects bring, each with its own forms and answers. What they know stands in `Contacts` > `From Tools`, and on the page of the contact or product it leads to.
- `Launchpad` starts work by hand: a coworking, standalone or work-duty session, a free prompt to one
  member, or a routine. The first four are forms, and nothing starts until you press Start.
- `Installed Subsystems` > `Optional Features` installs, updates and uninstalls the parts of local AI and
  LanceDB, showing each plan first.
- `This Machine` > `Local AI` lists the local models, and sends a prompt, tests speech-to-text, or makes a
  `local` preset from a chat model.

With `--non-interactive` the console starts an agent CLI, not a shell. A line you pipe into it is a
prompt: a model reads it and decides what to run. So even a read-only tooling call through the console
costs a full model round trip. For a read, run the tool directly instead:

	bash "$MDLT_ORIGIN/myx/myx.distro-agents/sh-scripts/DistroAgentsTools.fn.sh" <operation> ...

Keep the console for work that needs an agent session.

	DistroAgentsConsole.sh [--manager] [--cli copilot|copilot-native|claude|claude-native|grok|grok-native|scaleway|deepseek] [--cli-auto] [--non-interactive] [args...]

	./DistroAgentsConsole.sh
	./DistroAgentsConsole.sh --cli claude-native
	./DistroAgentsConsole.sh --cli-auto --non-interactive "list the projects that changed today"
	./DistroAgentsConsole.sh --non-interactive "list the projects that changed today"
	echo "list the projects that changed today" | ./DistroAgentsConsole.sh --non-interactive

- Known CLIs, in preference order: `copilot`, `copilot-native`, `claude`, `claude-native`, `grok`,
  `grok-native`, `scaleway`. That order is the fallback, used when no CLI is configured. A harness leg
  that file discovery finds joins that scan after them.
- A name ending in `-native` runs the vendor's own CLI. `claude`, `copilot`, `grok`, `scaleway` and
  `deepseek` run this package's own harness against that service's API.
- `claude-native` runs the `claude` CLI already installed and signed in on this machine, using that
  existing login rather than any credential configured here.
- `grok` runs this package's own harness against xAI's API, and the vendor `grok` CLI is reached as
  `grok-native`. Configure it once with `DistroAgentsTools.fn.sh --owner-setup-grok`. It is one-shot
  only, like `scaleway` below.
- `scaleway` needs no vendor CLI installed at all — it works against Scaleway's own API, so it runs
  on a machine where nothing else is set up. Configure it once with
  `DistroAgentsTools.fn.sh --owner-setup-scaleway`. It is one-shot only: always pass
  `--non-interactive`, and it will tell you so if you forget.
- `deepseek` runs this package's own harness against DeepSeek's API, from
  `sh-lib/harness/AgentsDeepseekHarness.sh`. A preset selects it with `PRESET_CLI_SERVICE=deepseek`, and
  `DistroAgentsTools.fn.sh --owner-setup-deepseek --apply --set-as-default` stores its key and points
  `SPAWN_TIER_NORMAL` at that preset. It is one-shot only: pass `--non-interactive`.
- `--cli-auto` — for a start with no terminal, as `--non-interactive`: take the CLI of the preset the
  team's tier (`SPAWN_TIER_NORMAL`) names, or the first installed one from the order above when none is configured. On a
  terminal it opens the manager screen, as a plain start does.
- `--cli <name>` — start that CLI. A CLI missing from `PATH` is an error; there is no fallback.
- No `--cli` given — on a terminal, the manager screen. With no terminal, the same as `--cli-auto`: the
  configured CLI, else the first installed one from the order above, else a bash session. A configured
  CLI missing from `PATH` is an error, the same as naming it with `--cli`.
- `--non-interactive` — one-shot, no attached terminal.
	- Supported for `copilot`, `copilot-native`, `claude`, `claude-native`, `grok`, `deepseek` and
	  `scaleway`. Not for `grok-native`.
	- Remaining arguments are joined into one prompt.
	- With no arguments, the prompt is read from stdin.
	- Exits with an error rather than falling back to bash when no CLI is available.


## Working with the team

[The team panel's own instructions](../vscode/magic-team/instructions.md) explain how to ask the team for work: whom to address, and what to expect back.
