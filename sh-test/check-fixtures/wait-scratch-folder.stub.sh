#!/usr/bin/env bash
# ^^^ for syntax checking in the editor only
##
## wait-scratch-folder.stub.sh -- one wait of the harness, in a process of its own, for AgentsWaitScratchFolderCheck.
## Takes: <origin> <scratch folder> <source path> [gone]. Gives: the wait's own result on stdout.
## `gone` removes the scratch folder just before the call, so the call starts with none.
## No `set -u`: the harness core reads its own unset-tolerant values, and a caller's `-u` is not how a call is made.
## No session identity: the call is the member's own, and it is not some other run's to answer for.
##
rigOrigin="$1" rigScratch="$2" rigSource="$3" rigRemove="${4:-}"
unset MDAT_SPAWN_AGENT MDAT_SPAWN_SESSION_ID MDAT_SESSION_ID CLAUDE_CODE_SESSION_ID CLAUDE_CODE_ENTRYPOINT MDAT_DATA_ROOT
MDLT_ORIGIN="$rigOrigin" ; export MDLT_ORIGIN
. "$rigOrigin/myx/myx.distro-agents/sh-lib/harness/AgentsHarnessWait.decl.include"
harnessAgent="magic-tester"
harnessScratch="$rigScratch"
[ "$rigRemove" != gone ] || rm -rf "$rigScratch"
## No mode, one file source, a zero bound: one round. A mode edits or reads the set of a session, and this call has none.
AgentsHarnessToolWait "file:$rigSource" "0" "" "" "" ""
