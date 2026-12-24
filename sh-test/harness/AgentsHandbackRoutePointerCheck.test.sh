#!/usr/bin/env bash
## Behavioural check on where a run with no session thread of its own sends its handback.
##   A. A pointer that names a session with no live coordinator run never routes a report into that session's thread, never a contact thread: the run goes to magic-coordinator by name.
##   B. A run with a spawner thread (the ApplyReview review beat: architect, parent-thread on its record) goes to the spawner's thread, addressed to the spawner's member.
##   C. Control: a run with its own thread keeps it, addressed to the coordinator.
##   D. A run whose parent thread is its own refused request thread goes to magic-coordinator by name.
set -u
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigPackage="$MDLT_ORIGIN/myx/myx.distro-agents"
[ -f "$rigPackage/sh-lib/harness/AgentsHarnessReports.decl.include" ] || { echo "⛔ ERROR: the harness include is not at the origin" >&2 ; exit 1 ; }
. "$rigPackage/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsHandbackRoutePointerCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
trap 'chmod -R u+w -- "$rigTmp" 2> /dev/null ; rm -rf -- "$rigTmp"' EXIT
rigWs="$rigTmp/ws"
rigSessions="$rigWs/.local/agents/sessions"
rigSpawned="$rigWs/.local/agents/spawned"
mkdir -p "$rigWs/.local/.agents" "$rigWs/.local/temp" "$rigSessions" "$rigSpawned" "$rigWs/.local/agents/schedule/duty-session" "$rigTmp/scratch" "$rigWs/.local/agents/members/magic-developer" "$rigWs/.local/agents/members/magic-coordinator" "$rigTmp/home/.agents/magic-team" || { echo "cannot make rig" >&2 ; exit 1 ; }
mkdir -p "$rigTmp/bin"
cat > "$rigTmp/bin/curl" <<'CURL'
#!/bin/sh
for a in "$@" ; do case "$a" in https://slack.com/api/*) m="${a#https://slack.com/api/}" ;; esac ; done
case "$m" in
	auth.test) printf '{"ok":true,"url":"https://rig.invalid/","user_id":"URIGBOT01"}\n' ;;
	conversations.replies|conversations.history) printf '{"ok":true,"messages":[{"ts":"1700000000.000500","user":"USTRANGER01","text":"a stranger question"}],"has_more":false}\n' ;;
	*) printf '{"ok":true}\n' ;;
esac
CURL
chmod +x "$rigTmp/bin/curl"
printf 'SLACK_CHANNEL_MAGIC_TEAM=C0RIGTEAM1\nSLACK_CHANNEL_HUMAN_OWNER=URIGOWNER\nSLACK_BOT_TOKEN=rig-token\n' > "$rigWs/.local/.agents/magic-team.agent.env"
printf '%s\t%s\n' magic-developer "$rigWs/.local/agents/members/magic-developer" magic-coordinator "$rigWs/.local/agents/members/magic-coordinator" > "$rigTmp/home/.agents/magic-team/members.registry"
## The pointer names a session whose thread is a contact's thread in the team channel, and whose only record is finished.
printf 'contact-sess\n' > "$rigWs/.local/agents/schedule/duty-session/magic-coordinator"
mkdir -p "$rigSessions/contact-sess" "$rigSpawned/contact-sess"
printf 'CRIGTLKB01:1700000000.000911\n' > "$rigSessions/contact-sess/session.thread"
printf -- '---\nsession-id: contact-sess\nspawn-id: contact-sess\nowner: magic-coordinator\nparent-spawn-id: none\nstatus: spawn-succeeded\nstarted-at: 2026-12-22 14:28 +0200\n---\n\n# rig\n' > "$rigSpawned/contact-sess/contact-sess.spawn.md"
## A parent session with no thread of its own, so a run of it falls to the pointer check.
mkdir -p "$rigSessions/dead-parent" "$rigSpawned/dead-parent"
printf -- '---\nsession-id: dead-parent\nspawn-id: dead-parent\nowner: magic-coordinator\nparent-spawn-id: none\nstatus: spawn-succeeded\n---\n\n# rig\n' > "$rigSpawned/dead-parent/dead-parent.spawn.md"
## The spawner session of the ApplyReview review beat: its own thread in the team channel.
mkdir -p "$rigSessions/spawner-sess" "$rigSpawned/spawner-sess"
printf 'C0RIGTEAM1:1700000000.000777\n' > "$rigSessions/spawner-sess/session.thread"
printf -- '---\nsession-id: spawner-sess\nspawn-id: spawner-sess\nowner: magic-developer\nparent-spawn-id: none\nstatus: spawn-succeeded\n---\n\n# rig\n' > "$rigSpawned/spawner-sess/spawner-sess.spawn.md"
rigRun(){ ## name, owner, with-own-thread (yes|no), ts suffix, parent-thread (may be empty)
	local rigRunThread="${5:-}"
	mkdir -p "$rigSpawned/run-$1" "$rigSessions/run-$1"
	{ printf -- '---\nsession-id: run-%s\nspawn-id: run-%s\nowner: %s\nparent-spawn-id: dead-parent\nparent-session-id: dead-parent\nparent-member: magic-developer\n' "$1" "$1" "$2" ; [ -z "$rigRunThread" ] || printf 'parent-thread: %s\n' "$rigRunThread" ; printf -- 'reports-to: none\nstatus: spawn-started\n---\n\n# rig\n' ; } > "$rigSpawned/run-$1/run-$1.spawn.md"
	if [ "$3" = yes ] ; then printf 'C0RIGTEAM1:1700000000.000%s\n' "$4" > "$rigSessions/run-$1/session.thread" ; fi
}
rigRun arch magic-architect no ; rigRun tester magic-tester no ; rigRun builder magic-developer yes 010 ; rigRun review magic-architect no "" "C0RIGTEAM1:1700000000.000777"
rigRun dutycall magic-architect no "" "C0RIGTEAM1:1700000000.000500"
cat > "$rigTmp/drive-route.sh" <<'DRIVER'
harnessScratch="$RIG_SCRATCH" ; harnessAgent="$RIG_AGENT"
harnessCurrentName=session-current ; harnessParentName=session-parent
. "$RIG_PACKAGE/sh-lib/harness/AgentsHarnessReports.decl.include"
routeTo="" ; routeAddress=""
AgentsHarnessReportRoute session-parent "" > /dev/null
printf 'to=[%s] address=[%s]\n' "$routeTo" "$routeAddress"
DRIVER
rigPass=0 ; rigFail=0
rigAssert(){ if [ "$2" = "$3" ] ; then printf '  PASS  %s\n' "$1" ; rigPass=$(( rigPass + 1 )) ; else printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFail=$(( rigFail + 1 )) ; fi ; }
rigRoute(){ ## run name, owner, own-thread (the run's own MDAT_SESSION_THREAD; empty for none), request threads (may be empty)
	env -i HOME="$rigTmp/home" PATH="$rigTmp/bin:$PATH" MMDAPP="$rigWs" MDLT_ORIGIN="$MDLT_ORIGIN" RIG_SCRATCH="$rigTmp/scratch" RIG_PACKAGE="$rigPackage" \
		RIG_AGENT="$2" MDAT_SPAWN_SESSION_ID="run-$1" MDAT_SESSION_ID="run-$1" ${3:+"MDAT_SESSION_THREAD=$3"} ${4:+"MDAT_CONVERSATION_THREADS=$4"} \
		bash "$rigTmp/drive-route.sh" 2>&1 | tail -1
}
echo "-- A. a run with no own thread and a dead duty pointer goes to magic-coordinator by name, never the contact thread --"
rigAssert "an architect review run routes to magic-coordinator, never the contact thread" "$( rigRoute arch magic-architect "" )" "to=[magic-coordinator] address=[magic-coordinator]"
rigAssert "a tester run routes to magic-coordinator, never the contact thread" "$( rigRoute tester magic-tester "" )" "to=[magic-coordinator] address=[magic-coordinator]"
echo "-- B. the ApplyReview review beat: an architect run with a spawner thread lands in the spawner's thread, addressed to the spawner's member --"
rigAssert "the architect review handback goes to the spawner's thread, addressed to magic-developer" "$( rigRoute review magic-architect "" )" "to=[C0RIGTEAM1:1700000000.000777] address=[magic-developer]"
echo "-- C. control: a run with its own thread keeps it, addressed to the coordinator --"
rigAssert "a builder run with its own thread routes there, addressed to the coordinator" "$( rigRoute builder magic-developer "C0RIGTEAM1:1700000000.000010" )" "to=[session-current] address=[magic-coordinator]"
echo "-- D. a run whose parent thread is its own refused request thread goes to magic-coordinator by name --"
rigAssert "a run spawned by a contact-request duty, refused request thread as parent thread, routes to magic-coordinator" "$( rigRoute dutycall magic-architect "C0RIGTEAM1:1700000000.000500" "C0RIGTEAM1:1700000000.000500" )" "to=[magic-coordinator] address=[magic-coordinator]"
if [ "$rigFail" -ne 0 ] ; then echo "⛔ HANDBACK ROUTE POINTER CHECK FAILED: $rigFail of $(( rigPass + rigFail )) assertion(s)" >&2 ; exit 1 ; fi
printf 'HANDBACK_ROUTE_POINTER: OK (%d assertions, offline, rig tree only)\n' "$rigPass"
