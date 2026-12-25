#!/usr/bin/env bash
## Behavioural check on the closing of a scoped tier ask, run rather than read, in a rig: the answerers whose answers count are the
## contacts that stand at tier-owner for the scope, read from the store by the one rule, never from a label in the answer. The
## configured owner is tier-owner by configuration. An answer from a contact that does not own the scope counts for nothing, and the
## first owner's answer decides. Held:
##   1. a yes from a contact that does not own the scope counts for nothing
##   2. an owner's answer decides, and a non-owner's yes beside it is ignored
##   3. the configured owner's answer counts as an owner's answer
##   4. a thread nobody answered, which the verdict reader prints as OPEN and a tab, settles nothing
## Offline; only the rig's own tree is read.
set -u
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigPackage="$MDLT_ORIGIN/myx/myx.distro-agents"
rigTool="$rigPackage/sh-scripts/DistroAgentsContacts.fn.sh"
rigRefuse(){ echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1 ; }
. "$rigPackage/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsContactsTierAskClosingCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
trap 'chmod -R u+w "$rigTmp" 2> /dev/null ; rm -rf -- "$rigTmp"' EXIT
rigFails=0 rigPasses=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then printf '  PASS  %s\n' "$1" ; rigPasses=$(( rigPasses + 1 ))
	else printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFails=$(( rigFails + 1 )) ; fi
}
rigData="$rigTmp/data"
rigWs="$rigTmp/ws" rigHome="$rigTmp/home" rigBin="$rigTmp/bin"
mkdir -p "$rigData/contacts/persons" "$rigWs/.local/temp" "$rigWs/.local/.agents" "$rigHome" "$rigBin"
cp "$rigPackage/sh-test/check-fixtures/harness-ask-check.curl.stub.sh" "$rigBin/curl" && chmod +x "$rigBin/curl" || rigRefuse "the fake curl could not be put in the rig"
rigAcct="$( id -un 2> /dev/null )" || rigAcct="unknown"
rigAcct="$( printf '%s' "$rigAcct" | LC_ALL=C tr -s ' \t\r\n' '_' )"
printf 'HUMAN_OWNER_CONSOLE_ACCOUNT=%s\nSLACK_CHANNEL_HUMAN_OWNER=URIGOWNER\nSLACK_CHANNEL_MAGIC_TEAM=CRIG00001\nSLACK_BOT_TOKEN=rig-bot-token-TEAM\n' "$rigAcct" > "$rigWs/.local/.agents/magic-team.agent.env"
for rigMember in keeper-x client-nrt magic-coordinator human-owner ; do
	mkdir -p "$rigWs/.local/agents/members/$rigMember"
	printf -- '---\nname: %s\ndescription: rig member\n---\n' "$rigMember" > "$rigWs/.local/agents/members/$rigMember/SKILL.md"
	printf 'rig\n' > "$rigWs/.local/agents/members/$rigMember/$rigMember.basic.md"
done
RIG_CURL_LOG="$rigTmp/curl.log" RIG_SCENARIO="$rigTmp"
export RIG_CURL_LOG RIG_SCENARIO
: > "$RIG_CURL_LOG"
## The fixtures go through the store's own writer (--collect-contact), as the sibling owners check seeds, so the record shape the
## reader parses is the writer's, not this check's guess.
rigSeed(){ ## id, tier, scope tiers
	rigAs=""
	rigContact "$rigTmp/seed-$1" --id "$1" --name "$1" --reached-by keeper-x
	rigContact "$rigTmp/seed-$1t" --id "$1" --tier "$2" --reached-by keeper-x
	[ "$3" = "-" ] || rigContact "$rigTmp/seed-$1s" --id "$1" --scope-tier "$3" --reached-by keeper-x
}
rigRun(){ ## result prefix, tool, words... -- rc in rigRc
	local runOut="$1" runTool="$2" ; shift 2
	( cd "$rigWs" && env -i MDAT_WORKSPACE_MODE=team-rig HOME="$rigHome" PATH="$rigBin:$PATH" MMDAPP="$rigWs" MDLT_ORIGIN="$MDLT_ORIGIN" \
		MDLT_OPTION="--run-from-path $MDLT_ORIGIN" MDAT_DATA_ROOT="$rigData" RIG_TMP="$rigTmp" RIG_CURL_LOG="$RIG_CURL_LOG" RIG_SCENARIO="$RIG_SCENARIO" \
		${rigAs:+MDAT_SPAWN_AGENT="$rigAs"} \
		bash -c 'case "$MMDAPP" in "$RIG_TMP"/*) ;; *) exit 99 ;; esac ; case "$MDAT_DATA_ROOT" in "$RIG_TMP"/*) ;; *) exit 99 ;; esac ; exec bash "$@"' rig "$runTool" "$@" ) \
		> "$runOut.out" 2> "$runOut.err" < /dev/null
	rigRc=$?
}
rigContact(){ ## result prefix, words after --collect-contact
	local contactOut="$1" ; shift
	rigRun "$contactOut" "$rigTool" --collect-contact "$@"
}
rigSeed own1 tier-admin farm=tier-owner
rigSeed own2 tier-client farm=tier-owner
rigSeed low tier-client -
rigDecide(){ ## scope, answers `<id>=<verdict>`... -- the closing decision
	env -i HOME="$rigTmp/home" PATH="/usr/bin:/bin" MDLT_ORIGIN="$MDLT_ORIGIN" MDAT_DATA_ROOT="$rigData" MDSC_CMD=rig bash -c \
		'. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/contacts/AgentsTools.ContactsTiers.decl.include" || exit 99 ; AgentsToolsContactsTiersTierAskDecide "$@"' rig "$@" 2>&1
}

echo "-- 1. a non-owner's yes counts for nothing --"
rigAssert "a team client's yes alone does not close the ask" "$( rigDecide farm 'low=yes' )" "open"

echo "-- 2. an owner's answer decides, a non-owner's yes beside it is ignored --"
rigAssert "an owner's no decides, the non-owner's yes ignored" "$( rigDecide farm 'low=yes' 'own1=no' )" "closed no own1"

echo "-- 3. the configured owner's answer counts --"
rigAssert "the configured owner's yes decides first" "$( rigDecide farm 'owner=yes' 'own1=no' 'own2=no' )" "closed yes owner"

echo "-- 4. an unanswered thread reads OPEN with a tab and settles nothing --"
: > "$rigTmp/settle.log"
env -i HOME="$rigTmp/home" PATH="/usr/bin:/bin" MDLT_ORIGIN="$MDLT_ORIGIN" MDAT_DATA_ROOT="$rigData" MDSC_CMD=rig RIG_TMP="$rigTmp" bash -c '
	. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/questions/AgentsTools.Authority.decl.include" || exit 99
	. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/contacts/AgentsTools.ContactsTiers.decl.include" || exit 99
	AgentsToolsEscalation(){ :; }
	AgentsToolsAuthority(){ [ "$2" != request-scope ] || printf farm ; }
	AgentsToolsEscalationThreadVerdict(){ printf "OPEN\t\n" ; }
	AgentsToolsAuthorityRequestSettle(){ printf "settled %s\n" "$2" >> "$RIG_TMP/settle.log" ; }
	printf "holder: own1 keeper-x C1 1.1 U1\n" > "$RIG_TMP/open.rec"
	AgentsToolsAuthorityTierAskRead "$RIG_TMP/open.rec"' rig > "$rigTmp/open.out" 2>&1
rigRc=$?
rigAssert "an open owner thread and an open holder thread settle nothing" "rc=$rigRc settled=$( grep -c settled "$rigTmp/settle.log" || : )" "rc=0 settled=0"

if [ "$rigFails" -ne 0 ] ; then
	echo "⛔ CONTACTS TIER ASK CLOSING CHECK FAILED: $rigFails of $(( rigPasses + rigFails )) assertion(s)" >&2 ; exit 1
fi
printf 'CONTACTS_TIER_ASK_CLOSING: OK (%d assertions, offline, rig tree only)\n' "$rigPasses"
