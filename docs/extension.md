# Extension

[Back to the README](../README.md)

## Adding your own team members

A workspace contributes members by declaring them in a project's `project.inf`:

	Declares: \
		magic-team:team-member:skillset/<member-name>:<host-glob> \

Put the member's own skill directory at that path, then re-run
`--install-skillset-symlinks` to register it.

## Adding your own channels

A project registers a communication channel the whole workspace can address by name, with one
`Declares` entry per channel:

	Declares: \
		magic-team:comms-channel:<channel-name>:<service>:<channel-address> \

`<service>` is one of the drivers (`slack`, `email`, `telegram`, `printback`); `<channel-address>` is
that driver's address (a Slack conversation id, an e-mail address, a Telegram chat id, a session id
for the root-native `printback` kind). The name resolves through the communication-channel-id
abstraction, with the drivers ordered by preference — `slack`, then `email`, then `telegram`, then
`printback`.

## Adding your own tools

A tool of a project appears in the Manager Console and in the Hub after one line in its `project.inf`:

	Declares: \
		magic-team:part:<id>:<folder> \

"Tools of a project" in the documentation of `myx.distro-.local` (`docs/project-tools.md`) explains the two files of that folder.

`--part-list` prints the tools you may open, and `--part-call <part> <call>` makes one call. `--part-gather inbox|dashboard|directory` asks every tool what it brings to that place.

A project that is not trusted waits for the owner. `DistroAgentsContacts.fn.sh --access-projects` lists what waits, `--access-project-read` shows what it declares, and `--access-project-approve <project> <digest>` approves exactly that state.
