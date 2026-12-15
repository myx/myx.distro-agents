#!/usr/bin/env bash
## Takes a session id in $1 and MDLT_ORIGIN, RIG_FAKE, RIG_TMP: calls AgentsToolsSessionControlStart for it with the stand-in
## origin, descriptors 5 and 9 open, and prints its answer, then `rc <status> seconds <taken> monitor <on|off>`.
. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib"/*/AgentsTools.Registries.decl.include || exit 90
. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib"/*/AgentsTools.SessionControlStart.decl.include || exit 91
## The start reads a session's records through the per-session list; it is loaded before the origin becomes the stand-in.
. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/session/AgentsTools.StartedRecords.decl.include" || exit 92
## So is every other file the start loads at a call: the stand-in origin holds the tooling script alone.
. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/run/AgentsTools.RunProcessesBegan.decl.include" || exit 93
. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/common/AgentsTools.ThreadLock.decl.include" || exit 93
. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/common/AgentsTools.FileMtime.decl.include" || exit 93
. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/session/AgentsTools.RegistrySpawnedSessions.decl.include" || exit 93
. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/session/AgentsTools.SessionStore.Paths.decl.include" || exit 93
MDLT_ORIGIN="$RIG_FAKE"
exec 5> "$RIG_TMP/fn.fd5" 9> "$RIG_TMP/fn.fd9"
fnFrom="$SECONDS"
AgentsToolsSessionControlStart "$1" ; fnRc=$?
printf "rc %s seconds %s monitor %s\n" "$fnRc" "$(( SECONDS - fnFrom ))" "$( case "$-" in (*m*) echo on ;; (*) echo off ;; esac )"
