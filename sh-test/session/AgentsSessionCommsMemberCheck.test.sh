#!/usr/bin/env bash
## Behavioural check on the member a session is read as (AgentsToolsSessionCommsMember, sh-lib/session/AgentsTools.SessionComms.decl.include),
## asked on every comms tick of every session. Held:
##   1. THE SESSION'S OWN RECORD (spawned/<session>/<session>.spawn.md) is the one read, though a record of the same id stands in another
##      folder that sorts before it (the shape a resumed run leaves): the owner is the session's own.
##   2. NO OWN RECORD: a record of the id in another folder is read.
##   3. NO RECORD AT ALL: the kept per-session list is asked.
## The function is lifted from the include; the reader of a record's key and the per-session list are stand-ins that note what they are handed.
set -u
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set}"
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigRefuse(){
	echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1
}
rigInclude="$( grep -l -E '^AgentsToolsSessionCommsMember\(\)[{]' "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib"/*/*.include 2> /dev/null )"
case "$rigInclude" in ''|*$'\n'*) rigRefuse "AgentsToolsSessionCommsMember is defined in no one include of sh-lib/*/: ${rigInclude:-none}" ;; esac
rigLift="$( awk -v fnName=AgentsToolsSessionCommsMember -f "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/AgentsFunctionLift.awk" "$rigInclude" )" || rigRefuse "AgentsToolsSessionCommsMember was not found in $rigInclude"
. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/rig-owner-writes.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsSessionCommsMemberCheck )" || exit 1
trap 'rm -rf -- "$rigTmp"' EXIT
rigSession="rig-member-session"
rigWs="$rigTmp/ws"
rigSpawned="$rigWs/.local/agents/spawned"
## The two records by the store's own writer, before the stand-ins below replace the readers it loads.
printf -- '---\nowner: rig-own-member\n---\n' | rigOwnerSpawnPut "$rigSession" || rigRefuse "the session's own record could not be written"
printf -- '---\nowner: rig-other-member\n---\n' | rigOwnerStore AgentsSpawnRecordWrite "$rigSession" a-resumed-elsewhere || rigRefuse "the record in another folder could not be written"
MMDAPP="$rigWs"
eval "$rigLift"
## The key reader answers a record's owner from the record, and notes the record it was handed; the list notes that it was asked.
## The list's file is guarded by its gate, so the gate is stood in too, or the guard loads the file and its real list replaces the stand-in.
AgentsToolsFrontmatterKey(){ printf '%s\n' "$1" >> "$rigTmp/read.log" ; LC_ALL=C sed -n "s/^$2: //p" "$1" | head -1 ; }
AgentsToolsStartedRecords(){ :; }
AgentsToolsSpawnedSessionRecords(){ printf 'list %s\n' "$1" >> "$rigTmp/read.log" ; }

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
