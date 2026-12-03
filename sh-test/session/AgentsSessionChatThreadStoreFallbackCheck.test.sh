#!/usr/bin/env bash
## RED SCENE for item 9 of the session-delivery epic: the thread lookup reads the spawned-sessions registry, and a
## thread no row of it carries still has to find the session that keeps it.
## AgentsToolsSessionChatThreadSessions (sh-lib/session/AgentsTools.SessionChatCopies.include:39) answers from the
## registry's tenth column alone. A session whose record carries no `session-thread:` header leaves that column `-`,
## and the send into its thread then finds no session at all: magic-coordinator measured 622 of 1551 store threads in
## that state on 2026-12-03 11:44 +0200.
## Held, the real function against a rig's own store, offline:
##   1. CONTROL: a thread a registry row carries answers, and names that row's session.
##   2. CONTROL of the fixture: the rebuilt registry carries that thread in its tenth column, and that session's own
##      folder names a different thread, so an answer to 1 can only have come from the registry.
##   3. A thread no registry row carries answers from the session store, naming the session whose session.thread it is.
##   4. The sending session is not named for a thread only it keeps.
##   5. CONTROL: a thread no session keeps answers nothing, and fails.
## Red today: 3 of 5. Offline: the registry is the store's own rebuild over this rig, and no Slack call is made.
set -u
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set}"
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigPkg="$MDLT_ORIGIN/myx/myx.distro-agents"
rigRefuse(){
	echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1
}
[ -f "$rigPkg/sh-lib/session/AgentsTools.SessionChatCopies.include" ] || rigRefuse "the session chat copies include is not at the origin"
[ -f "$rigPkg/sh-lib/session/AgentsTools.RegistrySpawnedSessions.include" ] || rigRefuse "the registry include is not at the origin"
. "$rigPkg/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsSessionChatThreadStoreFallbackCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
trap 'rm -rf -- "$rigTmp"' EXIT
rigWs="$rigTmp/ws"
rigHome="$rigTmp/home"
mkdir -p "$rigWs/.local/agents/spawned" "$rigWs/.local/agents/sessions" "$rigHome" || exit 1

rigRegThread="CRIGREG01:1700000000.000001"
rigStoreThread="CRIGSTOR1:1700000000.000002"
rigOtherThread="CRIGOTHR1:1700000000.000003"
rigAbsentThread="CRIGNONE1:1700000000.000004"

## A run of its own, its record naming the registry thread: the one store write the registry is rebuilt from.
mkdir -p "$rigWs/.local/agents/spawned/rig-reg-run"
{
	printf -- '---\nsession-id: rig-reg-sess\nspawn-id: rig-reg-run\nhost: rigbox\nworkspace: rigws\n'
	printf 'owner: magic-tester\nstatus: spawn-started\nstarted-at: 2026-12-03 10:00 +0200\n'
	printf 'session-thread: %s\n---\n\n# Spawn session: rig-reg-sess\n' "$rigRegThread"
} > "$rigWs/.local/agents/spawned/rig-reg-run/rig-reg-run.spawn.md"

## THE FOLDERS. The registry's session keeps a folder, and that folder names ANOTHER thread: an answer naming
## rig-reg-sess can then only have come from the registry. The store's session is named by no row: its record
## carries no session-thread header, which is the state 622 live threads are in.
mkdir -p "$rigWs/.local/agents/sessions/rig-reg-sess" "$rigWs/.local/agents/sessions/rig-store-sess" "$rigWs/.local/agents/sessions/rig-sender"
printf '%s\n' "$rigOtherThread" > "$rigWs/.local/agents/sessions/rig-reg-sess/session.thread"
printf '%s\n' "$rigStoreThread" > "$rigWs/.local/agents/sessions/rig-store-sess/session.thread"
printf '%s\n' "$rigAbsentThread" > "$rigWs/.local/agents/sessions/rig-sender/session.thread"
mkdir -p "$rigWs/.local/agents/spawned/rig-store-run"
{
	printf -- '---\nsession-id: rig-store-sess\nspawn-id: rig-store-run\nhost: rigbox\nworkspace: rigws\n'
	printf 'owner: magic-tester\nstatus: spawn-started\nstarted-at: 2026-12-03 10:01 +0200\n'
	printf -- '---\n\n# Spawn session: rig-store-sess\n'
} > "$rigWs/.local/agents/spawned/rig-store-run/rig-store-run.spawn.md"

rigRun(){ ## the words of a call in a clean shell of the rig
	env -i HOME="$rigHome" PATH="/usr/bin:/bin:/usr/sbin:/sbin" MMDAPP="$rigWs" MDLT_ORIGIN="$MDLT_ORIGIN" bash -c "$1" 2>&1
}
rigRun '. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/session/AgentsTools.RegistrySpawnedSessions.include" || exit 3
AgentsToolsRegistrySpawnedSessionsRebuild' > "$rigTmp/rebuild.out" || rigRefuse "the registry could not be rebuilt: $( cat "$rigTmp/rebuild.out" )"
[ -s "$rigWs/.local/agents/spawned-sessions.registry" ] || rigRefuse "the rebuilt registry is empty, so no row could carry a thread"
rigLookup(){ ## conversation:thread, the sending session (may be empty) -- the answer, and its status
	env -i HOME="$rigHome" PATH="/usr/bin:/bin:/usr/sbin:/sbin" MMDAPP="$rigWs" MDLT_ORIGIN="$MDLT_ORIGIN" bash -c \
		'. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/session/AgentsTools.SessionChatCopies.include" || exit 3
AgentsToolsSessionChatThreadSessions "$1" "$2" ; printf "rc=%s\n" "$?"' _ "$1" "${2:-}" 2>&1
}

rigFails=0 rigPasses=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then
		printf '  PASS  %s\n' "$1" ; rigPasses=$(( rigPasses + 1 ))
	else
		printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFails=$(( rigFails + 1 ))
	fi
}
rigSessions(){ ## a lookup's answer -- the session names it printed, spaced
	printf '%s\n' "$1" | LC_ALL=C awk -F'\t' '$1 != "" && $1 !~ /^rc=/ { printf "%s ", $2 ; }'
}

echo "-- 1. control: a thread a registry row carries answers, naming that row's session --"
rigAnswer="$( rigLookup "$rigRegThread" )"
rigAssert "the registry row's thread names its session" "$( rigSessions "$rigAnswer" )" "rig-reg-sess "
rigAssert "the answer is the rig's own root" "$( printf '%s\n' "$rigAnswer" | LC_ALL=C awk -F'\t' 'NF == 2 { print $1 ; exit ; }' )" "$rigWs"

echo "-- 2. control of the fixture: the registry carries the thread, and the folder disagrees with it --"
rigAssert "the rebuilt registry carries the thread in its tenth column" \
	"$( LC_ALL=C awk -v want="$rigRegThread" '$10 == want { print $2 ; }' "$rigWs/.local/agents/spawned-sessions.registry" )" "rig-reg-sess"
rigAssert "and that session's own folder names another thread" \
	"$( cat "$rigWs/.local/agents/sessions/rig-reg-sess/session.thread" )" "$rigOtherThread"

echo "-- 3. a thread no registry row carries answers from the session store --"
rigAnswer="$( rigLookup "$rigStoreThread" )"
rigAssert "the store's thread names the session that keeps it" "$( rigSessions "$rigAnswer" )" "rig-store-sess "
rigAssert "and its status is a success" "$( printf '%s\n' "$rigAnswer" | LC_ALL=C sed -n 's/^rc=//p' )" "0"

echo "-- 4. the sending session is not named for a thread only it keeps --"
rigAssert "a thread only the sender keeps answers nothing" "$( rigSessions "$( rigLookup "$rigAbsentThread" rig-sender )" )" ""

echo "-- 5. control: a thread no session keeps answers nothing, and fails --"
rigAnswer="$( rigLookup "CRIGVOID1:1700000000.000099" )"
rigAssert "a thread of no session prints nothing" "$( rigSessions "$rigAnswer" )" ""
rigAssert "and its status is a failure" "$( printf '%s\n' "$rigAnswer" | LC_ALL=C sed -n 's/^rc=//p' )" "1"

if [ "$rigFails" -ne 0 ] ; then
	printf 'SESSION CHAT THREAD STORE FALLBACK: FAILED, %d of %d assertions red\n' "$rigFails" "$(( rigPasses + rigFails ))" >&2
	exit 1
fi
printf 'SESSION CHAT THREAD STORE FALLBACK: OK (%d assertions, offline)\n' "$rigPasses"
