#!/usr/bin/env bash
## Behavioural check on how often one holds call reads a member's rows of the grants index (AgentsToolsPermissionHolds, sh-lib/grants/AgentsTools.PermissionHolds.decl.include).
## The deny pass and the standing-rows walk both need the member's rows, so the call reads them once and hands them on. Held:
##   1. THE INSTRUMENT: a wrapper around AgentsToolsGrantsMemberRows counts its calls, and a call of it made here is counted
##   2. A FILE CALL (Read, Edit) reads the member's rows at most once, and the answer is as before
##   3. A TOOL CALL (WebFetch) reads them at most once, and the answer is as before
##   4. THE DENY PASS STILL DENIES: a path a deny row of the member names is not held, with the rows read once
## Offline, in a rig workspace whose members and index are its own; the index is the one the tool builds there.
set -u
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set}"
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigRefuse(){
	echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1
}
. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsPermissionHoldsRowsOnceCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
trap 'chmod -R u+w "$rigTmp" 2> /dev/null ; rm -rf -- "$rigTmp"' EXIT
rigWs="$rigTmp/ws"
mkdir -p "$rigWs/.local/temp" "$rigWs/.local/.agents" "$rigWs/.local/agents/members" "$rigWs/source/myx/rig-proj" || rigRefuse "the rig folders could not be made"
: > "$rigWs/.local/agents/members.registry"
printf 'Name: rig-proj\n' > "$rigWs/source/myx/rig-proj/project.inf"
mkdir -p "$rigWs/.local/agents/members/magic-developer"
printf -- '---\nname: magic-developer\ndescription: rig member\n---\n' > "$rigWs/.local/agents/members/magic-developer/SKILL.md"
printf 'rig\n' > "$rigWs/.local/agents/members/magic-developer/magic-developer.basic.md"
rigPass=0
rigFail=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then
		printf '  PASS  %s\n' "$1" ; rigPass=$(( rigPass + 1 ))
	else
		printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFail=$(( rigFail + 1 ))
	fi
}
## One holds call in the rig, the rows function wrapped to log each call: prints `<calls> <answer line>`.
rigCall(){ ## tool, target
	env -i MDAT_WORKSPACE_MODE=team-rig HOME="$rigTmp" PATH="/usr/bin:/bin:/usr/sbin:/sbin" MMDAPP="$rigWs" MDAT_DATA_ROOT="$rigTmp/data" MDLT_ORIGIN="$MDLT_ORIGIN" \
		MDLT_OPTION="--run-from-path $MDLT_ORIGIN" MDAT_SPAWN_AGENT=magic-developer MDAT_SPAWN_SESSION_ID=rig-session RIG_LOG="$rigTmp/rows.log" \
		bash -c '
			cd "$MMDAPP" && rigLib="$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib"
			. "$rigLib/grants/AgentsTools.PermissionHolds.decl.include" && . "$rigLib/grants/AgentsTools.Grants.decl.include" || exit 3
			eval "$( declare -f AgentsToolsGrantsMemberRows | sed "1s/.*/rigOrigRows()/" )"
			AgentsToolsGrantsMemberRows(){ printf "%s\n" "$2" >> "$RIG_LOG" ; rigOrigRows "$@" ; }
			if [ "$1" = instrument ] ; then AgentsToolsGrantsMemberRows "$MMDAPP" magic-developer > /dev/null 2>&1 ; printf "%s HOLDS-WALK-NOT-RUN\n" "$( wc -l < "$RIG_LOG" | tr -d " " )" ; exit 0 ; fi
			rigLayer="$( AgentsToolsPermissionHolds magic-developer "$1" "$2" rig-session 2> /dev/null )" && rigWord="HOLDS $rigLayer" || rigWord="NOT-HOLDS"
			printf "%s %s\n" "$( [ -f "$RIG_LOG" ] && wc -l < "$RIG_LOG" | tr -d " " || printf 0 )" "$rigWord"
		' rig "$1" "$2"
}
: > "$rigTmp/rows.log"

echo "-- 1. the instrument --"
rm -f "$rigTmp/rows.log"
rigAssert "a call of the rows function made here is counted" "$( rigCall instrument x | cut -d' ' -f1 )" "1"

echo "-- 2. a file call --"
rm -f "$rigTmp/rows.log"
rigGot="$( rigCall Read "$rigWs/.local/temp/x" )"
rigAssert "a read reads the rows at most once" "$( [ "${rigGot%% *}" -le 1 ] && printf 'once-or-less' || printf 'more:%s' "${rigGot%% *}" )" "once-or-less"
rigAssert "and the answer is the floor's, as before" "${rigGot#* }" "HOLDS floor"
rm -f "$rigTmp/rows.log"
rigGot="$( rigCall Edit "$rigWs/.local/temp/x" )"
rigAssert "an edit reads the rows at most once" "$( [ "${rigGot%% *}" -le 1 ] && printf 'once-or-less' || printf 'more:%s' "${rigGot%% *}" )" "once-or-less"

echo "-- 3. a tool call --"
rm -f "$rigTmp/rows.log"
rigGot="$( rigCall WebFetch https://example.org )"
rigAssert "a tool call reads the rows at most once" "$( [ "${rigGot%% *}" -le 1 ] && printf 'once-or-less' || printf 'more:%s' "${rigGot%% *}" )" "once-or-less"

echo "-- 4. the deny pass --"
rm -f "$rigTmp/rows.log"
rigGot="$( rigCall Read "$rigWs/.git/config" )"
rigAssert "a path under .git is denied by the member's deny row" "${rigGot#* }" "NOT-HOLDS"
rigAssert "with the rows read at most once" "$( [ "${rigGot%% *}" -le 1 ] && printf 'once-or-less' || printf 'more:%s' "${rigGot%% *}" )" "once-or-less"

if [ "$rigFail" -gt 0 ] ; then
	echo "⛔ PERMISSION HOLDS ROWS ONCE CHECK FAILED: $rigFail of $(( rigPass + rigFail )) assertion(s)" >&2 ; exit 1
fi
echo "PERMISSION_HOLDS_ROWS_ONCE: OK ($rigPass assertions, offline)"
