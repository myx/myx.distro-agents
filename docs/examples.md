# Examples

[Back to the README](../README.md)

## Set up the vendor claude CLI

A bare call reports what is missing and names the command that closes it:

	DistroAgentsTools.fn.sh --owner-setup-claude-native

Carry the setup out:

	DistroAgentsTools.fn.sh --owner-setup-claude-native --apply

Sign in once with `claude auth login`. Every workspace on the machine then uses that sign-in.

## Store a secret without exposing it

	DistroAgentsTools.fn.sh --agents-config-option <member> --upsert-from-stdin <key>

## Run one prompt without a session

	./DistroAgentsConsole.sh --non-interactive "list the projects that changed today"
	echo "list the projects that changed today" | ./DistroAgentsConsole.sh --non-interactive

## Open and use a keep-alive console session

	DistroAgentsTools.fn.sh --console-start
	DistroAgentsTools.fn.sh --console-list
	DistroAgentsTools.fn.sh --console-send <channel> -- <command...>
	DistroAgentsTools.fn.sh --console-stop <channel>

## Compare two team texts

	AgentTestingTools.fn.sh --request-wording-comparison --why "the rule change" --arm old=team-before.md --arm new=team-after.md --case second-route-around-a-refusal

## Compare a queued skill edit

	AgentLibrarianTools.fn.sh --queue-test inquiry-20261219T1200Z-update-skill-ab12cd34.md

## Read a comparison, or cancel it

	DistroAgentsTesting.fn.sh --retest-result <request-id>
	DistroAgentsTesting.fn.sh --retest-cancel <request-id>

## Give a test lane its own Python

Make a disposable Python in `<lane-folder>/python`, with the requirements installed. The call prints the path of that Python:

	DistroAgentsTesting.fn.sh --test-python <lane-folder> --python-version 3.11 --requirements <file>

The lane folder is an absolute path. `--python-version` and `--requirements` are optional. Take the environment away, and keep the folder:

	DistroAgentsTesting.fn.sh --test-python <lane-folder> --remove
