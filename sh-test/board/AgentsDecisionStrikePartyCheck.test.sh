#!/usr/bin/env bash
## Behavioural check on who a recorded decision's drop may be put to (board task 2026-11-18T0024Z): a strike asks
## the line's own confirmer, the human-owner, or a contact at tier-admin or tier-owner over the item, and refuses
## every other party at ask time, so no readback is opened whose own close would throw its answer away. Each
## refused party is paid for by a party that must be let through, so a guard that refuses everything fails too.
## A strike asks before it marks, so a party let through leaves its line unmarked and opens one readback.
## Offline: the board and the questions store are this rig's own, with a Slack-shaped fake curl first on PATH.
set -u
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set}"
rigTool="$MDLT_ORIGIN/myx/myx.distro-agents/sh-scripts/DistroAgentsQuestions.fn.sh"
rigToolsFn="$MDLT_ORIGIN/myx/myx.distro-agents/sh-scripts/DistroAgentsTools.fn.sh"
rigMember="magic-tester"
rigRefuse(){
	echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1
}
[ -f "$rigTool" ] || rigRefuse "the questions tool is not at the origin this workspace resolves: $rigTool"
[ -f "$rigToolsFn" ] || rigRefuse "the tools dispatcher is not at the origin this workspace resolves: $rigToolsFn"
[ -r "${MDAT_SKILLSET_ROOT:-}/$rigMember/$rigMember.basic.md" ] || rigRefuse "MDAT_SKILLSET_ROOT does not hold $rigMember, so the tool would have no identity to ask under"
. "${MDLT_ORIGIN}/myx/myx.distro-agents/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsDecisionStrikePartyCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
trap 'rm -rf -- "$rigTmp"' EXIT
rigStore="$rigTmp/ws/.local/agents/pending"
rigBoard="$rigTmp/data/board"
mkdir -p "$rigStore" "$rigTmp/home" "$rigTmp/bin" "$rigTmp/scenario" "$rigTmp/ws/.local/.agents" \
	"$rigTmp/ws/.local/questions" "$rigTmp/skills" "$rigTmp/data/contacts/persons" "$rigTmp/ws/.local/agents/cache"
for rigState in backlog pending running review blocked parked processed archived retained ; do mkdir -p "$rigBoard/$rigState" ; done
## Nothing here may reach Slack: the Slack-shaped fake curl is first on PATH, and its log is where a post is counted.
cp "${MDLT_ORIGIN}/myx/myx.distro-agents/sh-test/check-fixtures/harness-ask-check.curl.stub.sh" "$rigTmp/bin/curl" || rigRefuse "the fake curl fixture is missing from the package"
chmod +x "$rigTmp/bin/curl"
PATH="$rigTmp/bin:$PATH"
RIG_SCENARIO="$rigTmp/scenario"
RIG_CURL_LOG="$rigTmp/scenario/curl.log"
export PATH RIG_SCENARIO RIG_CURL_LOG
: > "$RIG_CURL_LOG"
[ "$( command -v curl )" = "$rigTmp/bin/curl" ] || rigRefuse "the fake curl is not first on PATH"
printf 'SLACK_CHANNEL_MAGIC_TEAM=CRIG00001\nSLACK_CHANNEL_HUMAN_OWNER=URIGOWNER\nSLACK_BOT_TOKEN=rig-bot-token-TEAM\n' > "$rigTmp/ws/.local/.agents/magic-team.agent.env"
printf 'SLACK_USER_TOKEN=rig-user-token-STRIKE\n' > "$rigTmp/ws/.local/.agents/$rigMember.agent.env"
## The identity cache the tooling resolves a member's Slack account from: its first line is the lock generation,
## written empty here so this rig's own rows are the ones read. Two members are given one, since a readback is
## posted to the party by that account.
printf '%s\n' "$( printf '' | LC_ALL=C cksum )" 'magic-coordinator=UCOORD0001=-=-=-=-' 'magic-architect=UARCH00001=-=-=-=-' > "$rigTmp/ws/.local/agents/cache/slack-identities.cache"

. "${MDLT_ORIGIN}/myx/myx.distro-agents/sh-test/check-fixtures/rig-owner-writes.include.sh" || exit 1
rigOwnerWs="$rigTmp/ws" rigOwnerData="$rigTmp/data" rigOwnerHome="$rigTmp/home" rigOwnerSkills="$rigTmp/skills"
rigOwnerBoardReady
## The one contact this rig holds, at tier-admin, seeded as its sibling check seeds one: it holds the rights over
## every item, so no item need name it. A contact is reached through the client-* member of its organisation, so the
## rig holds that member, its organisation, and the contact's Slack coordinate on that member's own team.
mkdir -p "$rigTmp/data/contacts/organisations" "$rigTmp/skills/client-rig"
printf -- '---\ntype: contact-organisation\norganisation-id: rig-org\ndisplay-name: Rig Organisation\ndomain: rig.slack.invalid\n---\n# Organisation: Rig Organisation\n\n## Log\n\n' > "$rigTmp/data/contacts/organisations/rig-org.md"
printf -- '---\nmaintainers: rig\n---\nrig identity\n' > "$rigTmp/skills/client-rig/client-rig.basic.md"
printf '# rig armed\n' > "$rigTmp/skills/client-rig/client-rig.armed.md"
printf -- '---\nname: client-rig\n---\n\n# client-rig, set up in the rig workspace\n' > "$rigTmp/skills/client-rig/SKILL.md"
printf 'CLIENT_SLACK_USER_TOKEN=rig-user-token-RIGADMIN\nCLIENT_SLACK_WORKSPACE_DOMAIN=rig.slack.invalid\n' > "$rigTmp/ws/.local/.agents/client-rig.agent.env"
printf -- '---\ntype: contact\ncontact-id: rig-admin\ndisplay-name: Rig Admin\norganisation: rig-org\ntier: tier-admin\nreached-by: client-rig\nslack-id: client-rig:URIGADMIN1\n---\n\n# Contact: rig admin\n\n## Log\n' > "$rigTmp/data/contacts/persons/rig-admin.md"
printf -- '---\ntype: contact\ncontact-id: rig-projadmin\ndisplay-name: Rig Project Admin\norganisation: rig-org\nscope-tiers: rig-proj=tier-admin\nreached-by: client-rig\nslack-id: client-rig:URIGPROJA\n---\n\n# Contact: rig project admin\n\n## Log\n' > "$rigTmp/data/contacts/persons/rig-projadmin.md"
printf -- '---\ntype: contact\ncontact-id: rig-prodadmin\ndisplay-name: Rig Product Admin\norganisation: rig-org\nscope-tiers: rig-widget=tier-owner\nreached-by: client-rig\nslack-id: client-rig:URIGPRODO\n---\n\n# Contact: rig product admin\n\n## Log\n' > "$rigTmp/data/contacts/persons/rig-prodadmin.md"

rigPassCount=0
rigFailCount=0
rigAssert(){
	if [ "$2" = "$3" ] ; then
		printf '  PASS  %s\n' "$1" ; rigPassCount=$(( rigPassCount + 1 ))
	else
		printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFailCount=$(( rigFailCount + 1 ))
	fi
}
## The member set the ask is posted under: a member holds an identity only where its own skill folder is found.
mkdir -p "$rigTmp/members"
for rigMemberDir in "${MDAT_SKILLSET_ROOT:-}"/*/ ; do
	rigMemberDir="${rigMemberDir%/}"
	[ -d "$rigMemberDir" ] || continue
	[ -e "$rigTmp/members/${rigMemberDir##*/}" ] || cp -R "$rigMemberDir" "$rigTmp/members/${rigMemberDir##*/}"
done
rigOp(){ ## output name, arguments... -- one call of the questions tool in this rig
	local opOut="$1" ; shift
	rigRc=0
	( cd "$rigTmp/ws" && env -u MDAT_SPAWN_AGENT -u MDAT_SPAWN_SESSION_ID -u CLAUDE_CODE_SESSION_ID -u CLAUDE_CODE_ENTRYPOINT MDAT_WORKSPACE_MODE=team-rig HOME="$rigTmp/home" MMDAPP="$rigTmp/ws" \
		MDLT_ORIGIN="$MDLT_ORIGIN" MDAT_SKILLSET_ROOT="$rigTmp/members" MDAT_DATA_ROOT="$rigTmp/data" MDAT_HARNESS_WAIT_TIMEOUT=1 \
		bash "$rigTool" "$@" ) > "$rigTmp/$opOut" 2> "$rigTmp/$opOut.err" || rigRc=$?
}
rigToolsOp(){ ## output name, arguments... -- one call of the tools dispatcher in this rig
	local opOut="$1" ; shift
	rigRc=0
	( cd "$rigTmp/ws" && env -u MDAT_SPAWN_AGENT -u MDAT_SPAWN_SESSION_ID MDAT_WORKSPACE_MODE=team-rig HOME="$rigTmp/home" MMDAPP="$rigTmp/ws" \
		MDLT_ORIGIN="$MDLT_ORIGIN" MDAT_SKILLSET_ROOT="$rigTmp/members" MDAT_DATA_ROOT="$rigTmp/data" \
		bash "$rigToolsFn" "$@" ) > "$rigTmp/$opOut" 2> "$rigTmp/$opOut.err" || rigRc=$?
}
rigSection(){ ## item file -> its Decisions lines, in file order
	LC_ALL=C awk '/^## Decisions[ \t]*$/ { on = 1 ; next ; } on && /^##? / { on = 0 ; } on && /^- / { print ; }' "$1"
}
rigRecords(){ ## how many readback records the store holds
	LC_ALL=C ls "$rigStore"/*.md 2> /dev/null | wc -l | tr -d ' '
}
## One row of the table: its own item, carrying one line whose confirmer the row names, or no readback behind it.
## A row gets its own item, so the readback a row opens belongs to it and to no other row. A refused party is the
## party guard's own refusal: its message is counted, and nothing else changed -- no readback, no post, no mark.
## A party let through leaves the line unmarked too, since a strike asks before it marks.
rigRow(){ ## row name, want (refused|taken), the party, the confirming account (- for none), the reason, [the item's own scope header]
	local rowName="$1" rowWant="$2" rowParty="$3" rowBy="$4" rowWhy="$5" rowScope="${6:-}"
	local rowItem="task-20261008T1300Z-rig-party-$rowName" rowText="The rig clause of $rowName stays."
	local rowLine rowRecords rowGot rowWantGot
	{ printf -- '---\ntype: task\nowner: %s\n' "$rigMember" ; [ -z "$rowScope" ] || printf '%s\n' "$rowScope" ; printf -- '---\n\n# Rig party %s\n' "$rowName" ; } | rigOwnerBoardPut running "$rowItem.md"
	if [ "$rowBy" = - ] ; then
		rigToolsOp "write-$rowName" --intern-op-decisions-append "$rigMember" "$rowItem" --kind resolved --text "$rowText"
	else
		printf -- '---\nstatus: reply-received\nowner: %s\nkind: readback\naddress-to: human-owner\nitem: %s\nverdict: yes\nanswered-by: %s\nresolved-at: 2026-10-08 12:30 +0300\n---\n\n# Question asked\n\n# 🔁 Readback\n\nConfirm my reading.\n\n**📥 What I understood**\n%s\n\n**📎 Where it came from**\nthe rig\n' \
			"$rigMember" "$rowItem" "$rowBy" "$rowText" > "$rigTmp/ws/.local/questions/rb-$rowName.md"
		rigOp "write-$rowName" --record-decision --team-member "$rigMember" "$rowItem" --kind resolved --text "$rowText" --readback "rb-$rowName"
	fi
	[ "$rigRc" -eq 0 ] || rigRefuse "row $rowName: its line was not recorded: $( cat "$rigTmp/write-$rowName.err" )"
	rowLine="$( rigSection "$rigBoard/running/$rowItem.md" | LC_ALL=C grep -F -- "$rowText" | head -1 )"
	[ -n "$rowLine" ] || rigRefuse "row $rowName: its line is not in the item's Decisions"
	rowRecords="$( rigRecords )"
	rigOp "row-$rowName" --record-decision --team-member "$rigMember" "$rowItem" --strike "$rowLine" --reason "$rowWhy" --with "$rowParty"
	## The three things this guard decides: its own refusal said, a readback opened, the line left unmarked. The post
	## is not one of them: a member party's answer comes back through Slack, and a contact's by its own organisation,
	## so how many messages went out is the ask path's business and not this guard's.
	rowGot="$( LC_ALL=C grep -c 'holds tier-admin or tier-owner over' "$rigTmp/row-$rowName.err" ):$(( $( rigRecords ) - rowRecords )):$( rigSection "$rigBoard/running/$rowItem.md" | LC_ALL=C grep -c 'struck by ' )"
	rowWantGot="$( [ "$rowWant" = taken ] && echo 0 || echo 1 ):$( [ "$rowWant" = taken ] && echo 1 || echo 0 ):0"
	rigAssert "row $rowName: $rowParty against a line confirmed by ${rowBy/-/no one} -- $rowWant" "$rowGot" "$rowWantGot"
	## A row that went wrong says what the run answered, so a refusal for a reason other than the guard is read here.
	[ "$rowGot" = "$rowWantGot" ] || printf '        out: %s\n        err: %s\n' "$( LC_ALL=C sed -n 1p "$rigTmp/row-$rowName" )" "$( LC_ALL=C sed -n 1p "$rigTmp/row-$rowName.err" )"
}

echo "-- rows 1 and 2: a party that neither confirmed the line nor holds rights over the item is refused at once --"
rigRow member refused magic-coordinator URIGOTHER "row1 the clause was withdrawn"
rigRow other refused magic-architect URIGOTHER "row2 the clause was withdrawn"
rigAssert "the refusal names the confirmer, the one who may be asked" "$( LC_ALL=C grep -c 'put the strike to URIGOTHER' "$rigTmp/row-other.err" )" 1

echo "-- rows 3 to 6: the human-owner, a line the human-owner confirmed, a line with no confirmer, a tier-admin contact --"
rigRow owner taken human-owner URIGOTHER "row3 the clause was withdrawn"
rigRow ownerline taken human-owner URIGOWNER "row4 the clause was withdrawn"
rigRow fake taken human-owner - "row5 no one confirmed it, so it is put to the human-owner"
rigRow fakeother refused magic-coordinator - "row6 no one confirmed it, and magic-coordinator may not ask it"
rigRow contact taken contact:rig-admin URIGOTHER "row7 the clause was withdrawn by the admin"

echo "-- rows 8 to 10: a contact's rights are read per project and per product the item names --"
rigRow projecttaken taken contact:rig-projadmin URIGOTHER "row8 the clause was withdrawn by the project admin" "projects: rig-other, rig-proj"
rigRow projectelsewhere refused contact:rig-projadmin URIGOTHER "row9 the clause was withdrawn elsewhere" "projects: rig-other"
rigRow producttaken taken contact:rig-prodadmin URIGOTHER "row10 the clause was withdrawn by the product admin" "products: rig-widget"

echo
printf 'DECISION_STRIKE_PARTY: %s passed, %s failed\n' "$rigPassCount" "$rigFailCount"
if [ "$rigFailCount" -ne 0 ] ; then
	echo "⛔ DECISION STRIKE PARTY CHECK FAILED: $rigFailCount of $(( rigPassCount + rigFailCount )) assertion(s)" >&2 ; exit 1
fi
echo "✅ DECISION STRIKE PARTY CHECK PASSED: $rigPassCount assertion(s)"
