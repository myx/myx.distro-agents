#!/usr/bin/env bash
## The --get-session-project-info operation of DistroAgentsSession.fn.sh: each lookup asks the distro the matching print form for the
## ids the session's registration selects, an unknown, missing or second lookup word runs nothing, and the registration is never
## changed. The distro is not run for real: AgentsContext, Require and Distro stand as stub functions the call's own bash sources
## before the tool file runs. Offline: every path under one temp tree.
set -u
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set}"
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigHere="$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib"
rigSession="${rigHere%/sh-lib}/sh-scripts/DistroAgentsSession.fn.sh"
rigRefuse(){
	echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1
}
[ -f "$rigSession" ] || rigRefuse "the session tool is not at the origin this run resolves: $rigSession"
. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsSessionProjectInfoCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
trap 'rm -rf -- "$rigTmp"' EXIT

rigPass=0 rigFail=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then
		printf '  PASS  %s\n' "$1" ; rigPass=$(( rigPass + 1 ))
	else
		printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFail=$(( rigFail + 1 ))
	fi
}

rigWs="$rigTmp/ws" ; rigSkills="$rigTmp/skills" ; rigHome="$rigTmp/home" ; rigId="rig-info-1"
mkdir -p "$rigSkills/magic-team" "$rigSkills/rig-a" "$rigWs/.local/.agents" "$rigWs/.local/agents/sessions/$rigId" "$rigHome" || rigRefuse "could not make the rig folders"
printf 'rig\n' > "$rigSkills/rig-a/rig-a.basic.md" ; printf 'rig\n' > "$rigSkills/rig-a/rig-a.armed.md"
printf 'rig\n' > "$rigSkills/magic-team/magic-team.basic.md" ; printf 'rig\n' > "$rigSkills/magic-team/magic-team.armed.md"
export MMDAPP="$rigWs"
type AgentsToolsSessionProjects > /dev/null 2>&1 || . "$rigHere/session/AgentsTools.SessionProjects.decl.include"

rigLog="$rigTmp/stub-calls.log"
cat > "$rigTmp/stubs.include.sh" <<'RIGSTUB'
AgentsContext(){ return 0 ; }
Require(){ return 0 ; }
Distro(){
	case " $* " in
		' ListDistroProjects --select-projects '*) printf 'rig/rig.alpha\n' ;;
		*) printf '%s|%s\n' "${MDSC_SELECT_PROJECTS:-}" "$*" >> "$RIG_STUB_LOG" ; printf 'printed by %s\n' "$1" ;;
	esac
}
RIGSTUB

rigOut="" rigRc=""
rigOp(){ ## lookup words...
	: > "$rigLog"
	rigRc=0
	( cd "$rigTmp" && env -i HOME="$rigHome" PATH="/usr/bin:/bin:/usr/sbin:/sbin" RIG_STUBS="$rigTmp/stubs.include.sh" RIG_SESSION_FN="$rigSession" \
		RIG_STUB_LOG="$rigLog" MMDAPP="$rigWs" MDLT_ORIGIN="$MDLT_ORIGIN" MDLT_OPTION="--run-from-path $MDLT_ORIGIN" \
		MDAT_SKILLSET_ROOT="$rigSkills" MDAT_SPAWN_AGENT="${rigMember-rig-a}" MDAT_SPAWN_SESSION_ID="$rigId" \
		bash -c '. "$RIG_STUBS" ; . "$RIG_SESSION_FN" "$@"' "$rigSession" --get-session-project-info "$@" > "$rigTmp/out" 2> "$rigTmp/err" < /dev/null ) || rigRc=$?
	rigOut="$( < "$rigTmp/out" )"
}
rigCall(){ cat "$rigLog" ; }

echo "-- 1. a session with no registration prints nothing --"
rigOp declares
rigAssert "rc 0, nothing printed, nothing asked" "$rigRc:[$rigOut]:[$( rigCall )]" "0:[]:[]"

AgentsToolsSessionProjectsAppend "$rigId" --select-projects rig.alpha || rigRefuse "the registration could not be written"
rigReg="$rigWs/.local/agents/sessions/$rigId/projects.selector"
rigRegBefore="$( cat "$rigReg" )"

echo "-- 2. each lookup asks its print form for the registered ids --"
rigOp names
rigAssert "names: the ids" "$rigRc:$rigOut" "0:rig/rig.alpha"
while read -r rigLookup rigWant ; do
	rigOp "$rigLookup"
	rigAssert "$rigLookup" "$rigRc:$( rigCall )" "0:rig/rig.alpha|$rigWant"
done <<'RIGCASES'
declares ListDistroDeclares --select-from-env
provides ListDistroProvides --select-from-env
merged-provides ListDistroProvides --select-from-env --merge-sequence
keywords ListDistroKeywords --select-from-env
merged-keywords ListDistroKeywords --select-from-env --merge-sequence
required ListDistroProjects --select-from-env --required
affected ListDistroProjects --select-from-env --affected
sequence ListDistroSequence --select-from-env
RIGCASES

echo "-- 3. a wrong call is refused and asks nothing --"
for rigWords in bogus '' 'names declares' ; do
	rigOp $rigWords
	rigAssert "refused: '$rigWords'" "$rigRc:[$rigOut]:[$( rigCall )]:$( grep -c -F 'syntax is one of names' "$rigTmp/err" )" "1:[]:[]:1"
done
rigMember="" ; rigOp names ; unset rigMember
rigAssert "a call from no member's session is refused" "$rigRc:[$rigOut]:$( grep -c -F "a call from no member's session" "$rigTmp/err" )" "1:[]:1"
rigAssert "the registration is unchanged by every call" "$( cat "$rigReg" )" "$rigRegBefore"

if [ "$rigFail" -ne 0 ] ; then
	echo "⛔ SESSION PROJECT INFO CHECK FAILED: $rigFail of $(( rigPass + rigFail )) assertion(s)" >&2
	echo "  fix:  sh-lib/session/AgentsTools.OpGetSessionProjectInfo.exec.include -- never the assertion" >&2
	exit 1
fi
printf 'SESSION_PROJECT_INFO: OK (%d assertions, offline)\n' "$rigPass"
