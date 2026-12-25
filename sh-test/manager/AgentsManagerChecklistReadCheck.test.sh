#!/usr/bin/env bash
## Behavioural check on --manager-session-checklist-read: a participant's checklist is found
## where the harness that writes it puts it -- the session's spawn record, named
## <session-id>.spawn.md, in whatever folder of spawned/ holds it -- and not by assuming the
## folder is named by the session id. Offline: a rig workspace of its own.
set -u
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set}"
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
rigWs="$( rigTempDir AgentsManagerChecklistReadCheck )" || exit 1
trap 'rm -rf -- "$rigWs"' EXIT
mkdir -p "$rigWs/.local/.agents" "$rigWs/.local/agents/spawned/folder-x" "$rigWs/.local/agents/sessions" "$rigWs/bin"
printf '#!/bin/sh\nexit 7\n' > "$rigWs/bin/curl" ; chmod +x "$rigWs/bin/curl"

rigPasses=0 rigFails=0
rigAssert(){ if [ "$2" = "$3" ] ; then printf '  PASS  %s\n' "$1" ; rigPasses=$(( rigPasses + 1 )) ; else printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFails=$(( rigFails + 1 )) ; fi ; }
rigRun(){ ( cd "$rigWs" && env -i HOME="$rigWs" PATH="$rigWs/bin:/usr/bin:/bin:/usr/sbin:/sbin" MMDAPP="$rigWs" MDLT_ORIGIN="$MDLT_ORIGIN" \
	MDLT_OPTION="--run-from-path $MDLT_ORIGIN" bash "$MDLT_ORIGIN/myx/myx.distro-agents/sh-scripts/DistroAgentsTools.fn.sh" "$@" ) 2> /dev/null ; }

echo "-- the record in a folder not named by the session id --"
printf -- '---\nspawn-id: sess-abc\n---\n' > "$rigWs/.local/agents/spawned/folder-x/sess-abc.spawn.md"
printf '# My list\n- [ ] one thing\n' > "$rigWs/.local/agents/spawned/folder-x/magic-tester.checklist.md"
rigAssert "the checklist is found there and printed whole" "$( rigRun --manager-session-checklist-read --session-id sess-abc magic-tester | tr '\n' ' ' )" "# My list - [ ] one thing "

echo "-- the folder named by the id, and the fallback under sessions/ --"
mkdir -p "$rigWs/.local/agents/spawned/sess-plain"
printf -- '---\nspawn-id: sess-plain\n---\n' > "$rigWs/.local/agents/spawned/sess-plain/sess-plain.spawn.md"
printf -- '- [x] done\n' > "$rigWs/.local/agents/spawned/sess-plain/keeper-rig.checklist.md"
rigAssert "a folder named by the id is found too" "$( rigRun --manager-session-checklist-read --session-id sess-plain keeper-rig )" "- [x] done"

mkdir -p "$rigWs/.local/agents/sessions/sess-bare"
printf -- '- [ ] from the session store\n' > "$rigWs/.local/agents/sessions/sess-bare/magic-tester.checklist.md"
rigAssert "a session with no record reads from sessions/<id>" "$( rigRun --manager-session-checklist-read --session-id sess-bare magic-tester )" "- [ ] from the session store"

echo "-- nothing to read is nothing, never an invention --"
rigAssert "a member with no checklist prints nothing" "$( rigRun --manager-session-checklist-read --session-id sess-abc keeper-rig )" ""
rigAssert "a session that is not there prints nothing" "$( rigRun --manager-session-checklist-read --session-id sess-gone magic-tester )" ""
rigAssert "and a bad member name is refused, not read" "$( rigRun --manager-session-checklist-read --session-id sess-abc 'bad/name' > /dev/null 2>&1 ; echo $? )" 1

if [ "$rigFails" = 0 ] ; then printf 'MANAGER_CHECKLIST_READ: OK (%s assertions, offline)\n' "$rigPasses" ; exit 0 ; fi
printf '⛔ MANAGER_CHECKLIST_READ CHECK FAILED: %s of %s assertion(s)\n' "$rigFails" "$(( rigPasses + rigFails ))" ; exit 1
