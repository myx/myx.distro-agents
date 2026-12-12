#!/usr/bin/env bash
## Behavioural check of the console take at the top of the comms reader's pass (code-craft: a kept index, never a walk on a pass). The
## console's one writer marks the session it leaves a message for (AgentsToolsSessionCommsMark) after the message is in place, and the
## mark stays while one is there (AgentsToolsSessionCommsSettle). AgentsToolsSessionCommsTakeAll in a rig of three thousand session folders,
## the take itself recorded:
##   1. a pass takes the message of a marked session
##   2. two passes, nothing changed between them: neither reads a folder the writer did not mark, `all` included (the probe: a message left
##      by hand with no mark, which any walk of the store takes)
##   3. a message the writer leaves between two passes (AgentsToolsSessionCommsInject) is taken by the next pass
##   4. a message the writer puts in place while the settle removes the mark keeps the session marked, and the next pass takes it
##   5. the settle keeps the mark of a session whose inbox still holds a message and whose outbox holds no post
##   6. control: nothing the writer left is left to take
## Red before the change: the `all` pass walked every session's inbox and took the unmarked message, and the settle cleared the mark of a
## session whose message landed during it, or whose inbox held a message beside an empty outbox.
## Offline: a rig workspace of this check's own; nothing is sent.
set -u
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set}"
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigPkg="$MDLT_ORIGIN/myx/myx.distro-agents"
. "$rigPkg/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsSessionCommsTakeMarkedCheck )" || exit 1
trap 'rm -rf -- "$rigTmp"' EXIT
rigPass=0 ; rigFail=0
rigAssert(){ ## what, got, want
	if [ "$2" = "$3" ] ; then printf '  PASS  %s\n' "$1" ; rigPass=$(( rigPass + 1 ))
	else printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFail=$(( rigFail + 1 )) ; fi
}
rigSessions="$rigTmp/ws/.local/agents/sessions"
rigWork="$rigTmp/ws/.local/agents/comms/work"
mkdir -p "$rigSessions" "$rigWork" || exit 1
bash -c 'i=0 ; while [ $i -lt 3000 ] ; do mkdir "$1/rig$( printf %05d $i )-0000" ; i=$(( i + 1 )) ; done' rig "$rigSessions"
rigMarked="rig00007-0000" ; rigUnmarked="rig02999-0000" ; rigEmpty="rig00100-0000" ; rigWriter="rig01500-0000" ; rigRace="rig02000-0000" ; rigKept="rig02500-0000"
mkdir -p "$rigSessions/$rigMarked/chat.inbox" "$rigSessions/$rigUnmarked/chat.inbox" "$rigSessions/$rigEmpty/chat.inbox" "$rigSessions/$rigRace/chat.inbox" "$rigSessions/$rigKept/chat.inbox"
printf 'magic-rig -> all:\nhello\n' > "$rigSessions/$rigMarked/chat.inbox/20261127T000000Z.a.msg"
printf 'magic-rig -> all:\nhello\n' > "$rigSessions/$rigUnmarked/chat.inbox/20261127T000000Z.b.msg"
printf '1\n' > "$rigWork/$rigMarked" ; printf '1\n' > "$rigWork/$rigEmpty"
MMDAPP="$rigTmp/ws" bash -c '. "$1" || exit 9' rig "$rigPkg/sh-lib/session/AgentsTools.SessionComms.decl.include" \
	|| { echo "⛔ ERROR: the session comms include did not load -- refusing to report a result" >&2 ; exit 1 ; }
rigTake(){ ## argument for the take: run it in the rig, the take recorded instead of sent
	MMDAPP="$rigTmp/ws" rigPkg="$rigPkg" bash -c '
		. "$rigPkg/sh-lib/session/AgentsTools.SessionComms.decl.include" || exit 9
		AgentsToolsSessionCommsTake(){ printf "%s\n" "$1" ; rm -f "$2" ; }
		AgentsToolsSessionCommsTakeAll '"$1"' 2> /dev/null'
}
rigSettle(){ ## session, a message to land as the mark is removed (empty: none): the settle run in the rig, its rc printed
	MMDAPP="$rigTmp/ws" rigPkg="$rigPkg" bash -c '
		. "$rigPkg/sh-lib/session/AgentsTools.SessionComms.decl.include" || exit 9
		rigSettleSession="$1" rigSettleLand="$2"
		rm(){ case "$*" in *"/comms/work/$rigSettleSession") [ -z "$rigSettleLand" ] || printf "magic-rig -> all:\nraced\n" > "$rigSettleLand" ;; esac ; command rm "$@" ; }
		AgentsToolsSessionCommsSettle "$rigSettleSession" 2> /dev/null ; printf "%s" "$?"
	' rig "$1" "$2"
}

echo "-- 1. a pass takes the marked session alone --"
rigAssert "the sessions taken by a pass" "$( rigTake '' | tr '\n' ' ' )" "$rigMarked "
echo "-- 2. two passes with nothing changed read no unmarked folder, all or not --"
rigAssert "a second pass, then one asked for all: nothing taken, the unmarked message where it was" "$( rigTake '' | tr '\n' ' ' )|$( rigTake all | tr '\n' ' ' )|$( ls "$rigSessions/$rigUnmarked/chat.inbox" )" "||20261127T000000Z.b.msg"
echo "-- 3. the writer's message between two passes is taken by the next --"
rigAssert "the writer left it and marked its session" "$( printf 'hello\n' | MMDAPP="$rigTmp/ws" rigPkg="$rigPkg" bash -c '. "$rigPkg/sh-lib/session/AgentsTools.SessionComms.decl.include" || exit 9 ; MDSC_CMD=rig AgentsToolsSessionCommsInject "$1" magic-rig all > /dev/null 2>&1' rig "$rigWriter" ; printf '%s:' "$?" ; [ -f "$rigWork/$rigWriter" ] && printf marked )" "0:marked"
rigAssert "the next pass takes it" "$( rigTake '' | tr '\n' ' ' )" "$rigWriter "
echo "-- 4. a message put in place while the settle removes the mark keeps the session marked --"
printf '1\n' > "$rigWork/$rigRace"
rigAssert "the settle says something is left, and the mark stands" "$( rigSettle "$rigRace" "$rigSessions/$rigRace/chat.inbox/20261127T000001Z.r.msg" ):$( [ -f "$rigWork/$rigRace" ] && echo marked )" "1:marked"
rigAssert "the next pass takes it" "$( rigTake '' | tr '\n' ' ' )" "$rigRace "
echo "-- 5. the settle keeps the mark of an inbox that holds a message beside an empty outbox --"
printf 'magic-rig -> all:\nkept\n' > "$rigSessions/$rigKept/chat.inbox/20261127T000002Z.k.msg" ; printf '1\n' > "$rigWork/$rigKept"
rigAssert "the settle says something is left, and the mark stands" "$( rigSettle "$rigKept" "" ):$( [ -f "$rigWork/$rigKept" ] && echo marked )" "1:marked"
rigAssert "control: a settled session with nothing left loses its mark" "$( rigSettle "$rigEmpty" "" ):$( [ -f "$rigWork/$rigEmpty" ] && echo marked )" "0:"
echo "-- 6. control: nothing the writer left is left to take --"
rigAssert "the pass after them takes the kept one, then nothing" "$( rigTake '' | tr '\n' ' ' )|$( rigTake '' | tr '\n' ' ' )" "$rigKept |"

if [ "$rigFail" -ne 0 ] ; then
	echo "⛔ SESSION COMMS TAKE MARKED CHECK FAILED: $rigFail of $(( rigPass + rigFail )) assertion(s)" >&2 ; exit 1
fi
printf 'SESSION_COMMS_TAKE_MARKED: OK (%d assertions, offline, rig workspace only)\n' "$rigPass"
