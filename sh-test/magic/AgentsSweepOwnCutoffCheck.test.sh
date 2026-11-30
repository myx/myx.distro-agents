#!/usr/bin/env bash
## Every caller keeps its OWN cut-off. One --intern-op-sweep-input-scan runs against the sweep
## fixture (a fake Slack) with two client members: the team part must resume from the
## calling member's own stored last_swept_ts, client-fix1 from its own, client-fix2 (none
## stored) from the default window, and no member's value may show up in another's part.
## A stated cut-off moves the team part only. Then --sweep-state-advance: creates,
## advances, keeps the body, refuses backwards and future values, is a no-op on the same
## value, and the next scan resumes from the advanced pointer.
## Offline: temp trees only, under one `env -i` guard; no real store, no network.
set -u
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigPackage="$MDLT_ORIGIN/myx/myx.distro-agents"

rigRefuse(){
	echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1
}
[ -f "$rigPackage/sh-test/check-fixtures/sweep-concurrency.curl.stub.sh" ] || rigRefuse "the sweep fixture is missing from the package"
. "${MDLT_ORIGIN:-$MMDAPP/.local}/myx/myx.distro-agents/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
. "${MDLT_ORIGIN:-$MMDAPP/.local}/myx/myx.distro-agents/sh-test/check-fixtures/rig-owner-writes.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsSweepOwnCutoffCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
trap 'rm -rf -- "$rigTmp"' EXIT

rigPassCount=0
rigFailCount=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then
		printf '  PASS  %s\n' "$1" ; rigPassCount=$(( rigPassCount + 1 ))
	else
		printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFailCount=$(( rigFailCount + 1 ))
	fi
}

rigNow="$( date +%s )"
rigTeamTs="$(( rigNow - 1000 )).000100"
rigClientTs="$(( rigNow - 2000 )).000200"
rigExplicitTs="$(( rigNow - 3000 )).000300"
rigDir="$rigTmp/fix"
## Each note is written into the rig's own workspace as its inbox's own member: the owner writes read neither by themselves.
mkdir -p "$rigDir/bin" "$rigDir/home" "$rigDir/ws/.local/.agents" "$rigDir/ws/.local/temp" "$rigDir/ws/.local/agents/members/magic-coordinator" \
	"$rigDir/data/inboxes/magic-coordinator/incoming" "$rigDir/data/board/running" "$rigDir/data/audit"
cp "$rigPackage/sh-test/check-fixtures/sweep-concurrency.curl.stub.sh" "$rigDir/bin/curl" && chmod +x "$rigDir/bin/curl"
printf '# fixture\n' > "$rigDir/ws/.local/agents/members/magic-coordinator/SKILL.md"
printf 'SLACK_BOT_TOKEN=xoxb-fixture\nSLACK_CHANNEL_MAGIC_TEAM=CFIXTEAM001\nSLACK_CHANNEL_HUMAN_OWNER=UFIXOWNER01\n' > "$rigDir/ws/.local/.agents/magic-team.agent.env"
printf 'SLACK_USER_TOKEN=xoxp-fixture-coordinator\n' > "$rigDir/ws/.local/.agents/magic-coordinator.agent.env"
for rigClient in 1 2 ; do
	mkdir -p "$rigDir/ws/.local/agents/members/client-fix$rigClient"
	printf '# fixture\n' > "$rigDir/ws/.local/agents/members/client-fix$rigClient/SKILL.md"
	## A client's own token is a CLIENT_-prefixed setting (AgentsToolsCommsClientKey): its calls on the other side read no other.
	printf 'CLIENT_SLACK_USER_TOKEN=xoxp-fixture-client%s\nSLACK_CONVERSATIONS=CFIXAAAA00%s\n' "$rigClient" "$rigClient" > "$rigDir/ws/.local/.agents/client-fix$rigClient.agent.env"
done
rigNote="note-20260812T231137Z-sweep-state.md"
rigOwnerData="$rigDir/data" rigOwnerWs="$rigDir/ws" rigOwnerHome="$rigDir/home" rigOwnerMember=magic-coordinator rigOwnerInboxWrite magic-coordinator "$rigNote" -- '---\nlast_swept_ts: %s\n---\n\n# sweep-state-note\n\nteam body line\n' "$rigTeamTs"
rigOwnerData="$rigDir/data" rigOwnerWs="$rigDir/ws" rigOwnerHome="$rigDir/home" rigOwnerMember=client-fix1 rigOwnerInboxWrite client-fix1 "$rigNote" -- '---\nlast_swept_ts: %s\n---\n\n# sweep-state-note\n' "$rigClientTs"

## One tooling call in the fixture tree, guarded. rigSession names the member whose session the call comes from;
## empty, the call comes from no session: the console. rigLatency is the fake Slack's own wait per call, rigDms how
## many direct conversations its roster holds, and rigLeg the Slack leg's bound as the scan reads it (unset: its default).
rigSession=""
rigLatency=0
rigDms=2
rigLeg=""
rigMyxRoot="$( myx.common which lib/catMarkdown 2> /dev/null )" ; rigMyxRoot="${rigMyxRoot%/bin/lib/catMarkdown*}"
[ -n "$rigMyxRoot" ] || rigRefuse "myx.common answers no lib/catMarkdown, so the sweep could source no Parallel"
rigRun(){ ## out-name, args...
	local runName="$1" ; shift
	local runRc=0
	env -i MDAT_WORKSPACE_MODE=team-rig MYXROOT="$rigMyxRoot" HOME="$rigDir/home" PATH="$rigDir/bin:/usr/bin:/bin" MMDAPP="$rigDir/ws" MDAT_DATA_ROOT="$rigDir/data" \
		MDLT_ORIGIN="$MDLT_ORIGIN" MDLT_OPTION="--run-from-path $MDLT_ORIGIN" FIX_DIR="$rigDir" FIX_LATENCY="$rigLatency" FIX_DMS="$rigDms" FIX_TS="$rigNow" RIG_TMP="$rigTmp" \
		${rigSession:+MDAT_SPAWN_AGENT="$rigSession"} ${rigLeg:+ENV_MAGIC_SWEEP_SLACK_LEG_SECONDS="$rigLeg"} \
		bash -c '
			case "$MMDAPP" in "$RIG_TMP"/*) ;; *) exit 99 ;; esac
			case "$MDAT_DATA_ROOT" in "$RIG_TMP"/*) ;; *) exit 99 ;; esac
			case "$( command -v curl )" in "$RIG_TMP"/*) ;; *) exit 99 ;; esac
			cd "$MMDAPP" && exec bash "$MDLT_ORIGIN/myx/myx.distro-agents/sh-scripts/DistroAgentsTools.fn.sh" "$@"
		' rig "$@" > "$rigTmp/$runName.out" 2> "$rigTmp/$runName.err" || runRc=$?
	printf '%s' "$runRc" > "$rigTmp/$runName.rc"
}
## One member's own part of a sweep document.
rigPart(){ ## out-name, member
	LC_ALL=C awk -v want="# Incoming Communications Sweep -- $2" '
		/^# Incoming Communications Sweep -- / { inPart = ( $0 == want ) ; }
		inPart { print ; }
	' "$rigTmp/$1.out"
}
## The team part: everything before the first client heading.
rigTeamPart(){ ## out-name
	LC_ALL=C awk '/^# Incoming Communications Sweep -- client-/ { exit ; } { print ; }' "$rigTmp/$1.out"
}
rigHas(){ ## text, fixed string
	case "$1" in *"$2"*) printf yes ;; *) printf no ;; esac
}

echo "-- a sweep with no cut-off stated: every member resumes from its own --"
rigRun plain --intern-op-sweep-input-scan magic-coordinator
[ -s "$rigTmp/plain.out" ] || rigRefuse "the sweep printed no document: $( tail -3 "$rigTmp/plain.err" )"
rigTeam="$( rigTeamPart plain )" ; rigC1="$( rigPart plain client-fix1 )" ; rigC2="$( rigPart plain client-fix2 )"
rigAssert "control: both client parts are in the document" "$( [ -n "$rigC1" ] && [ -n "$rigC2" ] && printf yes || printf no )" yes
rigAssert "team resumes from its own stored position"       "$( rigHas "$( cat "$rigTmp/plain.err" )" "magic-coordinator: resuming from its own stored sweep position $rigTeamTs" )" yes
rigAssert "team part reads at its own cut-off"              "$( rigHas "$rigTeam" "cut-off --comms-since-utime $rigTeamTs" )" yes
rigAssert "client-fix1 resumes from its own stored position" "$( rigHas "$rigC1" "resumed-from: $rigClientTs (this member's own stored sweep position)" )" yes
rigAssert "client-fix1 reads at its own cut-off"            "$( rigHas "$rigC1" "cut-off --comms-since-utime $rigClientTs" )" yes
rigAssert "client-fix2, none stored, falls back to the default window" "$( rigHas "$rigC2" "resumed-from: none (none stated and none stored" )" yes
rigAssert "client-fix2 reads at the default window"         "$( rigHas "$rigC2" "cut-off defaulted to the last" )" yes
rigAssert "no shared cut-off: the team value is in no client part" "$( rigHas "$rigC1$rigC2" "$rigTeamTs" )" no
rigAssert "no shared cut-off: client-fix1 value is not in the team part or client-fix2" "$( rigHas "$rigTeam$rigC2" "$rigClientTs" )" no

echo "-- a stated cut-off moves the team part only --"
rigRun stated --intern-op-sweep-input-scan magic-coordinator --comms-since-utime "$rigExplicitTs"
rigTeam="$( rigTeamPart stated )" ; rigC1="$( rigPart stated client-fix1 )"
rigAssert "team part reads at the stated cut-off"           "$( rigHas "$rigTeam" "cut-off --comms-since-utime $rigExplicitTs" )" yes
rigAssert "client-fix1 still reads at its own"              "$( rigHas "$rigC1" "cut-off --comms-since-utime $rigClientTs" )" yes
rigAssert "the stated cut-off reaches no client"            "$( rigHas "$rigC1$( rigPart stated client-fix2 )" "$rigExplicitTs" )" no

echo "-- the sweep from magic-coordinator's own session still reads every client: each is swept as that client, through --client-operation-run --"
rigSession=magic-coordinator
rigRun session --intern-op-sweep-input-scan magic-coordinator
rigSession=""
rigC1="$( rigPart session client-fix1 )" ; rigC2="$( rigPart session client-fix2 )"
rigAssert "both client parts are in the document, and neither says that no scan was made" "$( [ -n "$rigC1" ] && [ -n "$rigC2" ] && printf yes || printf no ) $( rigHas "$rigC1$rigC2" "no scan was made -- this member recorded no coverage of its own" )" "yes no"
rigAssert "client-fix1 is read at its own cut-off, as it is from the console" "$( rigHas "$rigC1" "cut-off --comms-since-utime $rigClientTs" )" yes
rigAssert "each client part is what the same sweep from the console gives it, but for the times it prints" "$( [ "$( rigPart session client-fix1 | LC_ALL=C grep -c -e '^## ' )" = "$( rigPart plain client-fix1 | LC_ALL=C grep -c -e '^## ' )" ] && [ "$( rigPart session client-fix1 | LC_ALL=C grep -c -e '^## ' )" -gt 0 ] && printf alike || printf unlike )" alike
rigAssert "and no session is refused on the way" "$( rigHas "$( cat "$rigTmp/session.err" )" "this session acts as" )" no

echo "-- a client record that cannot be read is not a fallback --"
## A record that cannot be read is one no writer makes (the item writer gives every note its frontmatter), so it is put as it is.
mkdir -p "$rigDir/data/inboxes/client-fix2/incoming" && printf 'no frontmatter here\n' > "$rigDir/data/inboxes/client-fix2/incoming/$rigNote" \
	|| rigRefuse "the rig could not put the unreadable record"
rigRun broken --intern-op-client-sweep-input-scan client-fix2
rigAssert "the scan refuses"                                "$( cat "$rigTmp/broken.rc" )" 1
rigAssert "and says why"                                    "$( rigHas "$( cat "$rigTmp/broken.err" )" "no frontmatter block" )" yes
rm -f "$rigDir/data/inboxes/client-fix2/incoming/$rigNote"

echo "-- --sweep-state-advance --"
rigState(){ cat "$rigDir/data/inboxes/$1/incoming/$rigNote" 2>/dev/null ; }
rigWm(){ LC_ALL=C awk -f "$rigPackage/sh-lib/magic/AgentsMagicSweepStateWatermark.awk" < "$rigDir/data/inboxes/$1/incoming/$rigNote" 2>/dev/null ; }
## The member is the operation's own --team-member option: a bare first argument is its own, never the
## member, since the old positional was retired (AgentsContext.FrontDoor.include, S21.3).
rigNewTeam="$(( rigNow - 500 )).000001"
rigOwnerData="$rigDir/data" rigOwnerWs="$rigDir/ws" rigOwnerHome="$rigDir/home" rigOwnerMember=magic-coordinator rigOwnerInboxWrite magic-coordinator "$rigNote" -- '---\nlast_swept_ts: %s\nsource-UA-DB-last-swept-ts: 1.0\n---\n\n# sweep-state-note\n\nteam body line\n' "$rigTeamTs"
rigRun adv1 --sweep-state-advance --team-member magic-coordinator "$rigNewTeam"
rigAssert "advance succeeds"                                "$( cat "$rigTmp/adv1.rc" )" 0
rigAssert "the pointer moved"                               "$( rigWm magic-coordinator )" "$rigNewTeam"
rigAssert "the body is kept"                                "$( rigHas "$( rigState magic-coordinator )" "team body line" )" yes
rigAssert "stale per-source pointers are dropped"           "$( rigHas "$( rigState magic-coordinator )" "source-UA-DB-last-swept-ts" )" no
rigAssert "the other members' records are untouched"        "$( rigWm client-fix1 )" "$rigClientTs"
rigRun adv2 --sweep-state-advance --team-member magic-coordinator "$rigTeamTs"
rigAssert "backwards is refused"                            "$( cat "$rigTmp/adv2.rc" )" 1
rigAssert "and the pointer stays"                           "$( rigWm magic-coordinator )" "$rigNewTeam"
rigRun adv3 --sweep-state-advance --team-member magic-coordinator "$rigNewTeam"
rigAssert "the same value is a no-op"                       "$( cat "$rigTmp/adv3.rc" ):$( rigHas "$( cat "$rigTmp/adv3.err" )" "nothing written" )" 0:yes
rigRun adv4 --sweep-state-advance --team-member magic-coordinator "$(( rigNow + 86400 )).000000"
rigAssert "a future value is refused"                       "$( cat "$rigTmp/adv4.rc" ):$( rigWm magic-coordinator )" "1:$rigNewTeam"
rigRun adv5 --sweep-state-advance --team-member magic-coordinator "12x4"
rigAssert "a malformed value is refused"                    "$( cat "$rigTmp/adv5.rc" )" 1
rigNewClient="$(( rigNow - 100 )).5"
rigRun adv6 --sweep-state-advance --team-member client-fix2 "$rigNewClient"
rigAssert "a missing record is created"                     "$( cat "$rigTmp/adv6.rc" ):$( rigWm client-fix2 )" "0:$rigNewClient"

echo "-- the next pass resumes from the advanced pointers --"
rigRun next --intern-op-sweep-input-scan magic-coordinator
rigAssert "team resumes from its advanced pointer"          "$( rigHas "$( rigTeamPart next )" "cut-off --comms-since-utime $rigNewTeam" )" yes
rigAssert "client-fix2 resumes from its advanced pointer"   "$( rigHas "$( rigPart next client-fix2 )" "resumed-from: $rigNewClient (this member's own stored sweep position)" )" yes

echo "-- the Slack leg has its own bound, and a pass says what it did not reach --"
## S1.12's bound stops launching reads past ENV_MAGIC_SWEEP_SLACK_LEG_SECONDS, and the document names the sources it did not
## reach, so a truncated pass cannot read as a complete one. Held both ways: a leg whose stub Slack answers slower than the
## bound reports it, and the same rig inside the bound says nothing of any.
rigLatency=1 ; rigLeg=1
rigRun bounded --intern-op-sweep-input-scan magic-coordinator
rigAssert "a leg past its bound reports the bound it stopped at"  "$( rigHas "$( cat "$rigTmp/bounded.out" )" 'leg-bound: 1 s (ENV_MAGIC_SWEEP_SLACK_LEG_SECONDS)' )" yes
rigAssert "and names the sources it did not reach"              "$( rigHas "$( cat "$rigTmp/bounded.out" )" 'not-reached: ' )" yes
rigAssert "and the count it gives is not zero"                   "$( LC_ALL=C awk '$1 == "not-reached:" { print ( $2 + 0 > 0 ? "yes" : "no" ) ; exit ; }' "$rigTmp/bounded.out" )" yes
rigLatency=0 ; rigLeg=240
rigRun unbounded --intern-op-sweep-input-scan magic-coordinator
rigAssert "control: the same rig inside its bound reports no bound" "$( rigHas "$( cat "$rigTmp/unbounded.out" )" 'leg-bound: ' )" no
rigAssert "control: and no source is left unreached"             "$( rigHas "$( cat "$rigTmp/unbounded.out" )" 'not-reached: ' )" no
rigLatency=0 ; rigLeg=""

if [ "$rigFailCount" -ne 0 ] ; then
	echo "⛔ SWEEP OWN-CUTOFF CHECK FAILED: $rigFailCount of $(( rigPassCount + rigFailCount )) assertion(s)" >&2 ; exit 1
fi
printf 'SWEEP_OWN_CUTOFF: OK (%d assertions, offline, rig tree only)\n' "$rigPassCount"
