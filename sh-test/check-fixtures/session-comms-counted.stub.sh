#!/usr/bin/env bash
## Takes a body of shell code in $1 and MMDAPP, MDLT_ORIGIN, RIG_FORKS: runs it with the comms functions defined,
## and writes to RIG_FORKS a line `S` for each command it runs in a subshell.
. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib"/*/AgentsTools.SessionComms.decl.include || exit 9
type AgentsToolsSessionStorePathsToolsSessionChatDir > /dev/null 2>&1 || . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib"/*/AgentsTools.SessionStore.Paths.decl.include || exit 9
agentsCommsBeat15="$MMDAPP/.local/agents/comms/beat/b15" ; agentsCommsBeat60="$MMDAPP/.local/agents/comms/beat/b60"
set -T ; trap '[ "$BASH_SUBSHELL" = 0 ] || printf "S\n" >> "$RIG_FORKS"' DEBUG
eval "$1"
trap - DEBUG
