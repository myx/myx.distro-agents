#!/usr/bin/env bash
## Behavioural check on the scope field a tier ask carries on its pending-reply record, run rather than read, in a rig:
## a scoped ask's record carries `request-scope:` with the scope word, and a team ask's carries none, so a reader can tell
## which scope an ask about a contact's tier is for without parsing its words. The field is written by AgentsToolsContactsTiersTierAsk
## through the pending-reply open, and read back by AgentsToolsContactsTiersTierAskOpen. Held:
##   1. a member's --scope-tier call opens an ask whose record carries request-scope: <scope>
##   2. a member's --tier call opens an ask whose record carries no request-scope line
##   3. the next identical scoped call names the ask already standing
## Offline: the fake curl answers every request, so nothing here reaches Slack.
set -u
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigPackage="$MDLT_ORIGIN/myx/myx.distro-agents"
rigTool="$rigPackage/sh-scripts/DistroAgentsContacts.fn.sh"
rigRefuse(){ echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1 ; }
[ -f "$rigTool" ] || rigRefuse "the tool is not at the origin this workspace resolves: $rigTool"
[ -f "$rigPackage/sh-test/check-fixtures/harness-ask-check.curl.stub.sh" ] || rigRefuse "the fake curl fixture is missing from the package"
. "$rigPackage/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsContactsTierScopeCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
trap 'chmod -R u+w "$rigTmp" 2> /dev/null ; rm -rf -- "$rigTmp"' EXIT
rigFails=0 rigPasses=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then
		printf '  PASS  %s\n' "$1" ; rigPasses=$(( rigPasses + 1 ))
	else
		printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFails=$(( rigFails + 1 ))
	fi
}
rigWs="$rigTmp/ws" rigHome="$rigTmp/home" rigData="$rigTmp/data" rigBin="$rigTmp/bin"
mkdir -p "$rigWs/.local/temp" "$rigWs/.local/.agents" "$rigHome" "$rigData" "$rigBin"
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
rigAs=""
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
rigHas(){ ## fixed text, file -- how many lines of the file hold it
	grep -c -F -- "$1" "$2" 2> /dev/null || :
}
rigCount(){ ## regex, file -- how many lines match it
	grep -c -E -- "$1" "$2" 2> /dev/null || :
}
## One contact, held by a member, with no tier yet.
rigAs=keeper-x
rigContact "$rigTmp/bob" --id bob-one --name "Bob One"
rigAs=""
rigAssert "the rig's contact is recorded" "$rigRc $( rigHas 'CONTACT: bob-one created' "$rigTmp/bob.out" )" "0 1"

echo "-- 1. a member's scope call opens an ask whose record carries the scope --"
rigAs=client-nrt
rigContact "$rigTmp/sc1" --id bob-one --scope-tier rmm2=tier-client
rigAssert "the scope call asks, and writes no tier" "$rigRc" "1"
rigScopeAsk="$( sed -n 's/^ASKED\t//p' "$rigTmp/sc1.out" | LC_ALL=C cut -f3 )"
cp "$rigWs/.local/questions/$rigScopeAsk.md" "$rigTmp/scope.record" 2> /dev/null || :
rigAssert "the scoped ask's record carries request-scope with the scope word" "$( sed -n 's/^request-scope: //p' "$rigTmp/scope.record" 2> /dev/null )" "rmm2"

echo "-- 2. a member's team call opens an ask whose record carries no scope --"
rigContact "$rigTmp/m1" --id bob-one --tier tier-client
rigAssert "the team call asks" "$rigRc" "1"
rigTeamAsk="$( sed -n 's/^ASKED\t//p' "$rigTmp/m1.out" | LC_ALL=C cut -f3 )"
cp "$rigWs/.local/questions/$rigTeamAsk.md" "$rigTmp/team.record" 2> /dev/null || :
rigAssert "the team ask's record carries no request-scope line" "$( rigCount '^request-scope: ' "$rigTmp/team.record" )" "0"

echo "-- 3. the same scoped ask is named by the next identical call --"
rigContact "$rigTmp/sc2" --id bob-one --scope-tier rmm2=tier-client
rigAssert "the same scope call names the ask already standing" "$rigRc $( rigHas 'already asked as' "$rigTmp/sc2.err" )" "1 1"

if [ "$rigFails" -ne 0 ] ; then
	echo "⛔ CONTACTS TIER SCOPE CHECK FAILED: $rigFails of $(( rigPasses + rigFails )) assertion(s)" >&2 ; exit 1
fi
printf 'CONTACTS_TIER_SCOPE: OK (%d assertions, offline, rig tree only)\n' "$rigPasses"
