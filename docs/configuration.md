# Configuration

[Back to the README](../README.md)

## Workspaces, members and credentials

Tell the tooling which places it knows: every update registers its own workspace and the
places its projects declare; register one no project declares by hand:

	DistroAgentsTools.fn.sh --owner-workspace-list
	DistroAgentsTools.fn.sh --owner-workspace-upsert /path/to/workspace [--name <name>] [--kind workspace|directory] [--ceiling read-only|read-write]
	DistroAgentsTools.fn.sh --owner-workspace-forget <name>

Read and set a member's own configuration and credentials. Always pipe a secret
through `--upsert-from-stdin`, so it never appears in the process table. A member's own setting
for a system this workspace holds none of is read from the workspace it is set up in instead.
Team-wide settings are never borrowed this way.

	DistroAgentsTools.fn.sh --agents-config-option <member> --select-all
	DistroAgentsTools.fn.sh --agents-config-option <member> --upsert-from-stdin <key>

Check that the credential store stays locked down:

	DistroAgentsTools.fn.sh --owner-credential-store-verify
	DistroAgentsTools.fn.sh --owner-credential-store-self-test
	DistroAgentsTools.fn.sh --owner-credential-store-harden


## How settings behave

- A setting is read when a call needs it. A changed value is in force on the next spawn. Nothing is regenerated and nothing needs a reinstall.
- A read never creates a member's configuration. A write does.
- A mistyped or missing sub-command can create an empty configuration before it reports the error. That empty entry then looks like a configured member.
- Read with `DistroAgentsTools.fn.sh --agents-config-option <member> --select-all`. Look for the key you need, not only for the member.
- Check that the member exists before the first configuration call.

## The mode of a workspace

A workspace holds its mode, `MDAT_WORKSPACE_MODE`, among its settings. A mode is one of three:

- `just-agents` — work on this computer alone, with no team data. The operations that write a board, inbox, audit or contact item are refused, and no team-data store is cloned.
- `team-rig` — a rig: the team data is used and maintained here.
- `rig-client` — the workspace works through a remote team rig over a key-proved link. The carrier is named by the scheme of `MDAT_RIG_URL` (`ssh://`, `wss://`, `https://` or `local://<place name>`, see `docs/rig-carriers.md`).

A rig's installer writes the mode into the workspace settings. Where nothing sets it, the mode is `just-agents`, and a setting stands ahead of a value given in the environment.

`full-team-rig` is not a fourth mode. It is a `team-rig` whose team data has a shared persistence configured, today a git remote, and the tooling measures it at the call.

## Remove a setting

Two forms remove a setting, and they mean the same request:

- `KEY=` in a `--values-from-stdin` set.
- `--<option> ""` on the command line.

The tool answers "removed" or "is not set". It refuses to remove a key that the domain requires.

## Where team data lives

When `TEAM_DATA_DIRECTORY` is unset, the workspace uses its own hidden team data store. Set the key only to share team data between workspaces. Every check reports the unset key as fine, and shows the store it resolved.

## Register the MCP servers

`--install-vscode-integrations` registers this workspace's tooling in this workspace's own configuration. It never writes into another workspace's configuration. To register elsewhere, run the tool from there.

- VS Code and Copilot Chat read `.vscode/mcp.json`, under `servers`.
- Claude Code and the Copilot CLI read `.mcp.json`, under `mcpServers`. Claude Code does not read `.vscode/mcp.json`.
- The user-level `projects["<directory>"].mcpServers` entry is keyed by the exact directory. A session opened at a different depth sees no server.
- The `myx.common` entry points at the workspace's own installed copy. A workspace without that copy gets no entry, and the install reports an error.
