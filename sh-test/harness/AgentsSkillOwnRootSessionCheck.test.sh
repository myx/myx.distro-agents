#!/usr/bin/env bash
## Behavioural check that a member's skill loaded in a session recorded as another member says how it gets its own root session
## (AgentsHarnessSkillsSkill, sh-lib/harness/AgentsHarnessSkills.decl.include). Held:
##   1. A `skill` LOAD OF rig-member IN A SESSION RECORDED AS magic-coordinator opens with one line naming RootSession and rig-member.
##   2. control: the same load in a session recorded as rig-member opens with no such line, so row 1 is the difference of the two names.
## Red before the change: the load said nothing, and the member worked on under the recorded name.
## Offline and unmetered: --intern-tool reaches no endpoint and needs no credential.
set -u
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set}"
export MDLT_ORIGIN="${MDLT_ORIGIN:-$MMDAPP/.local}"
. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/rig-reply.include.sh" || { echo "⛔ ERROR: the rig's reply fixture is missing from the package -- refusing to report a result" >&2 ; exit 1 ; }
rigHarness="$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/harness/AgentsUniversalHarness.sh"
[ -f "$rigHarness" ] || { echo "⛔ ERROR: harness not found at the origin this workspace resolves: $rigHarness -- refusing to report a result" >&2 ; exit 1 ; }
. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsSkillOwnRootSessionCheck )" || exit 1
trap 'rm -rf -- "$rigTmp"' EXIT
rigWsSkills="$rigTmp/ws/.local/agents/members"
## The member a session is recorded as is one of the skillset: the harness records none it cannot find there.
mkdir -p "$rigTmp/home/.claude/skills" "$rigTmp/ws/source" "$rigWsSkills/rig-member" "$rigWsSkills/magic-coordinator" || exit 1
printf 'magic-coordinator\n' > "$rigWsSkills/magic-coordinator/magic-coordinator.basic.md"
printf -- '---\nname: rig-member\n---\nrig-member-boot\n' > "$rigWsSkills/rig-member/SKILL.md"
printf 'rig-member-basic\n' > "$rigWsSkills/rig-member/rig-member.basic.md"
printf 'rig-member-armed\n' > "$rigWsSkills/rig-member/rig-member.armed.md"
export HARNESS_PROVIDER_NAME="skill own root session check rig" HARNESS_SELF_NAME="AgentsSkillOwnRootSessionCheck.test.sh"
export HARNESS_ENDPOINT="https://harness-skill-own-root.invalid/v1/chat/completions" HARNESS_HOST="harness-skill-own-root.invalid" HARNESS_WIRE="OpenAiChat"
export HARNESS_CREDENTIAL_NAMES="none -- this check never reads one" HARNESS_MODEL_LIGHT="rig-light" HARNESS_MODEL_MAIN="rig-main" HARNESS_TOKEN_MAIN="rig-not-a-credential"
rigPass=0 ; rigFail=0
rigAssert(){ ## what, got, want
	if [ "$2" = "$3" ] ; then printf '  PASS  %s\n' "$1" ; rigPass=$(( rigPass + 1 ))
	else printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFail=$(( rigFail + 1 )) ; fi
}
rigLoad(){ ## the member the session is recorded as -- the first line of the load's result
	local rigOut
	rigOut="$( printf '%s' '{"skill":"rig-member"}' | env -u MDAT_SPAWN_AGENT -u MDAT_SPAWN_SESSION_ID MDAT_TEAM_MEMBER="$1" HOME="$rigTmp/home" MMDAPP="$rigTmp/ws" MDAT_SKILLSET_ROOT="$rigWsSkills" \
		"$rigHarness" --intern-tool Skill 2>/dev/null )" || :
	[ -n "$rigOut" ] || { echo "⛔ ERROR: no output from the Skill load as $1, so the tool was never exercised -- refusing to report a result" >&2 ; exit 1 ; }
	printf '%s\n' "$rigOut" | rigReplyBare | sed -n 1p
}

echo "-- 1. a load in a session recorded as another member names its own root session --"
rigFirst="$( rigLoad magic-coordinator )"
rigAssert "the first line names RootSession" "$( case "$rigFirst" in (*RootSession*) printf named ;; (*) printf "none: $rigFirst" ;; esac )" named
rigAssert "and rig-member" "$( case "$rigFirst" in (*rig-member*) printf named ;; (*) printf "none: $rigFirst" ;; esac )" named

echo "-- 2. control: a load in the member's own session says nothing of it --"
rigFirst="$( rigLoad rig-member )"
rigAssert "the first line names no RootSession" "$( case "$rigFirst" in (*RootSession*) printf "named: $rigFirst" ;; (*) printf none ;; esac )" none

if [ "$rigFail" -ne 0 ] ; then
	echo "⛔ SKILL OWN ROOT SESSION CHECK FAILED: $rigFail of $(( rigPass + rigFail )) assertion(s)" >&2 ; exit 1
fi
printf 'SKILL_OWN_ROOT_SESSION: OK (%d assertions, offline)\n' "$rigPass"
