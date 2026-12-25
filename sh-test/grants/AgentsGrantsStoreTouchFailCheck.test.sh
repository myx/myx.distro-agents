#!/usr/bin/env bash
## Behavioural check on a session's permission files when its grants change (AgentsToolsGrantsStoreTouchDir, sh-lib/grants/AgentsTools.Grants.decl.include).
## A revoke touches the store, and every permission file of the session is written again. A file that cannot be written again still holds the
## grant that was revoked, so it must not stay: the next call writes it afresh (AgentsToolsGrantsSessionEnsure). Held:
##   1. A FILE WRITTEN AGAIN holds the new rows, and stays.
##   2. A FILE THAT CANNOT BE WRITTEN AGAIN is removed, so the revoked grant is not allowed, and the call ends 0.
##   3. THE SAME FOR A JOINED STORE: its files are written again or removed alike.
##   4. A FILE WITH NO HEADER LINE is left as it is, as it has no fields to write it again from.
## Offline, in a rig folder; the file writer is stubbed, so only what the touch does with its answer is measured.
set -u
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set}"
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigRefuse(){
	echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1
}
rigInclude="$( grep -l -E '^AgentsToolsGrantsStoreTouchDir\(\)[{]' "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib"/*/*.include 2> /dev/null )"
case "$rigInclude" in ''|*$'\n'*) rigRefuse "AgentsToolsGrantsStoreTouchDir is defined in no one include of sh-lib/*/: ${rigInclude:-none}" ;; esac
. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsGrantsStoreTouchFailCheck )" || exit 1
trap 'rm -rf -- "$rigTmp"' EXIT
. "$rigInclude" || rigRefuse "the grants include does not load"
type AgentsToolsGrantsStoreTouchDir > /dev/null 2>&1 || rigRefuse "AgentsToolsGrantsStoreTouchDir is not in $rigInclude"
## The session store functions the rewrite asks for, and the file writer: here the writer fails for a store named `bad` and writes a new row for the others.
AgentsToolsSessionStore(){ :; }
AgentsToolsSessionStoreSessionStorePartsInto(){ printf -v "$1" '%s' "$rigTmp/ws" ; printf -v "$2" '%s' "${3##*/}" ; }
AgentsToolsGrantsSessionWrite(){ ## workspace, member, session id, sandbox input, sandbox output, origin skillset
	case "$3" in bad*) return 1 ;; esac
	printf 'header\t%s\t%s\t%s\t%s\nnew-row\n' "$2" "$4" "$5" "$6" > "$rigTmp/ws/.local/agents/sessions/$3/permissions.$2.index"
}
mkdir -p "$rigTmp/ws/.local/agents/sessions" || rigRefuse "the rig folders could not be made"
rigStore(){ ## name -- a store folder with one permission file that holds a revoked row
	mkdir -p "$rigTmp/ws/.local/agents/sessions/$1" || rigRefuse "a store folder could not be made"
	printf 'header\trig-member\tin\tout\torigin\nrevoked-row\n' > "$rigTmp/ws/.local/agents/sessions/$1/permissions.rig-member.index"
	: > "$rigTmp/ws/.local/agents/sessions/$1/grants"
}
rigPass=0
rigFail=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then
		printf '  PASS  %s\n' "$1" ; rigPass=$(( rigPass + 1 ))
	else
		printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFail=$(( rigFail + 1 ))
	fi
}
rigRows(){ ## store name -- the second line of its permission file, or none
	if [ -f "$rigTmp/ws/.local/agents/sessions/$1/permissions.rig-member.index" ] ; then sed -n 2p "$rigTmp/ws/.local/agents/sessions/$1/permissions.rig-member.index" ; else printf 'none' ; fi
}

echo "-- 1. a file written again holds the new rows --"
rigStore good
AgentsToolsGrantsStoreTouchDir "$rigTmp/ws/.local/agents/sessions/good"
rigAssert "the file holds the new row" "$( rigRows good )" "new-row"

echo "-- 2. a file that cannot be written again is removed --"
rigStore bad
AgentsToolsGrantsStoreTouchDir "$rigTmp/ws/.local/agents/sessions/bad"
rigAssert "the revoked row is not left" "$( rigRows bad )" "none"
rigAssert "the touch ends 0" "$( AgentsToolsGrantsStoreTouchDir "$rigTmp/ws/.local/agents/sessions/bad" ; echo $? )" "0"

echo "-- 3. the same for a joined store --"
rigStore main
rigStore bad-joined
rigStore good-joined
printf '%s\n%s\n' "$rigTmp/ws/.local/agents/sessions/bad-joined" "$rigTmp/ws/.local/agents/sessions/good-joined" > "$rigTmp/ws/.local/agents/sessions/main/grants.joined"
AgentsToolsGrantsStoreTouchDir "$rigTmp/ws/.local/agents/sessions/main"
rigAssert "the joined store that cannot be written again has none, the other has the new row" "$( rigRows bad-joined ):$( rigRows good-joined )" "none:new-row"

echo "-- 4. a file with no header line is left as it is --"
rigStore empty
: > "$rigTmp/ws/.local/agents/sessions/empty/permissions.rig-member.index"
AgentsToolsGrantsStoreTouchDir "$rigTmp/ws/.local/agents/sessions/empty"
rigAssert "the file stands" "$( [ -f "$rigTmp/ws/.local/agents/sessions/empty/permissions.rig-member.index" ] && printf stands || printf gone )" "stands"

if [ "$rigFail" -gt 0 ] ; then
	echo "⛔ GRANTS STORE TOUCH FAIL CHECK FAILED: $rigFail of $(( rigPass + rigFail )) assertion(s)" >&2 ; exit 1
fi
echo "GRANTS_STORE_TOUCH_FAIL: OK ($rigPass assertions, offline)"
