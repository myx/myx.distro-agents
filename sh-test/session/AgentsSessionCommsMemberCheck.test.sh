#!/usr/bin/env bash
## Behavioural check on the member a session is read as (AgentsToolsSessionCommsMember, sh-lib/session/AgentsTools.SessionComms.include),
## asked on every comms tick of every session. Held:
##   1. THE SESSION'S OWN RECORD (spawned/<session>/<session>.spawn.md) is the one read, though a record of the same id stands in another
##      folder that sorts before it (the shape a resumed run leaves): the owner is the session's own.
##   2. NO OWN RECORD: a record of the id in another folder is read, as before.
##   3. NO RECORD AT ALL: the kept per-session list is asked, as before.
## The function is lifted from the include; the reader of a record's key and the per-session list are stand-ins that note what they are handed.
set -u
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set}"
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigInclude="$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/session/AgentsTools.SessionComms.include"
rigRefuse(){
	echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1
}
[ -f "$rigInclude" ] || rigRefuse "the session comms include is not in the package: $rigInclude"
rigLift="$( LC_ALL=C awk '
	/^AgentsToolsSessionCommsMember\(\)\{/ { inFn = 1 ; }
	inFn { print ; }
	inFn && /^\}$/ { inFn = 0 ; seen++ ; }
	END { if ( seen != 1 ) exit 1 ; }
' "$rigInclude" )" || rigRefuse "AgentsToolsSessionCommsMember was not found in $rigInclude"
. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsSessionCommsMemberCheck )" || exit 1
trap 'rm -rf -- "$rigTmp"' EXIT
eval "$rigLift"
## The key reader answers a record's owner from the record, and notes the record it was handed; the list notes that it was asked.
AgentsToolsFrontmatterKey(){ printf '%s\n' "$1" >> "$rigTmp/read.log" ; LC_ALL=C sed -n "s/^$2: //p" "$1" | head -1 ; }
AgentsToolsSpawnedSessionRecords(){ printf 'list %s\n' "$1" >> "$rigTmp/read.log" ; }
rigSession="rig-member-session"
MMDAPP="$rigTmp/ws"
rigSpawned="$MMDAPP/.local/agents/spawned"
mkdir -p "$rigSpawned/$rigSession" "$rigSpawned/a-resumed-elsewhere" || rigRefuse "the rig store could not be made"
printf -- '---\nowner: rig-own-member\n---\n' > "$rigSpawned/$rigSession/$rigSession.spawn.md"
printf -- '---\nowner: rig-other-member\n---\n' > "$rigSpawned/a-resumed-elsewhere/$rigSession.spawn.md"

rigPass=0
rigFail=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then
		printf '  PASS  %s\n' "$1" ; rigPass=$(( rigPass + 1 ))
	else
		printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFail=$(( rigFail + 1 ))
	fi
}

echo "-- 1. the session's own record is read, though another folder's record of the id sorts before it --"
: > "$rigTmp/read.log"
rigGot="$( AgentsToolsSessionCommsMember "$rigSession" )"
rigAssert "the owner is the session's own" "$rigGot" "rig-own-member"
rigAssert "the record read is the session's own folder's" "$( sed "s#^$rigSpawned/##" "$rigTmp/read.log" | tr '\n' ' ' )" "$rigSession/$rigSession.spawn.md "

echo "-- 2. no own record: another folder's record of the id is read --"
rm -f "$rigSpawned/$rigSession/$rigSession.spawn.md"
: > "$rigTmp/read.log"
rigAssert "the owner is that record's" "$( AgentsToolsSessionCommsMember "$rigSession" )" "rig-other-member"

echo "-- 3. no record at all: the kept per-session list is asked --"
rm -f "$rigSpawned/a-resumed-elsewhere/$rigSession.spawn.md"
: > "$rigTmp/read.log"
AgentsToolsSessionCommsMember "$rigSession" > /dev/null
rigAssert "the list was asked for the session" "$( tr '\n' ' ' < "$rigTmp/read.log" )" "list $rigSession "

if [ "$rigFail" -ne 0 ] ; then
	echo "⛔ SESSION COMMS MEMBER CHECK FAILED: $rigFail of $(( rigPass + rigFail )) assertion(s)" >&2 ; exit 1
fi
printf 'SESSION_COMMS_MEMBER: OK (%d assertions, offline, rig tree only)\n' "$rigPass"
