#!/usr/bin/env bash
## The settings fallback where it meets the two sides of a client-* member, against a fixture machine of two workspaces.
## What is held: MAGIC.md, "What AgentsClientSettingsFallbackCheck holds". Offline: fake curl and python3, logging each call.
set -u
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set}"
rigHere="${MDLT_ORIGIN:=$MMDAPP/.local}/myx/myx.distro-agents/sh-lib"
rigTool="$MDLT_ORIGIN/myx/myx.distro-agents/sh-scripts/DistroAgentsTools.fn.sh"

rigRefuse(){
	echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1
}
[ -f "$rigTool" ] || rigRefuse "the tool is not at the origin this workspace resolves: $rigTool"
rigRealPython="$( command -v python3 )" || rigRefuse "no python3 on PATH to hand every other script to"
## A process this rig starts and signals later is noted with when it began, and is signalled only while its pid is still that process.
. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/rig-processes.include.sh" || rigRefuse "the rig's process helper is missing from the package: sh-test/check-fixtures/rig-processes.include.sh"
. "${MDLT_ORIGIN:-$MMDAPP/.local}/myx/myx.distro-agents/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsClientSettingsFallbackCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
## A loop in the code under test must end the check rather than hang it: nothing here legitimately runs long.
rigProcNote $$
( sleep 900 ; rigProcSignal TERM $$ ) > /dev/null 2>&1 &
rigDog=$! ; rigProcNote "$rigDog"
trap 'rigProcSignalWithChildren TERM "$rigDog" || : ; wait "$rigDog" 2> /dev/null || : ; chmod -R u+rwX -- "$rigTmp" 2> /dev/null ; rm -rf -- "$rigTmp"' EXIT
rigWork="$rigTmp/work" ; rigHome="$rigTmp/home"
rigIndexFile="$rigHome/.agents/magic-team/members.registry"
mkdir -p "$rigTmp/bin"
for rigFake in curl python3 ; do
	cp "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/client-systems-check.$rigFake.stub.sh" "$rigTmp/bin/$rigFake" \
		|| rigRefuse "the fake $rigFake fixture is missing from the package: $MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/client-systems-check.$rigFake.stub.sh"
	chmod +x "$rigTmp/bin/$rigFake"
done
PATH="$rigTmp/bin:$PATH"
[ "$( command -v curl )" = "$rigTmp/bin/curl" ] && [ "$( command -v python3 )" = "$rigTmp/bin/python3" ] \
	|| rigRefuse "the fake curl and python3 are not first on PATH, so this check would issue real requests"

rigFails=0 rigPasses=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then
		printf '  PASS  %s\n' "$1" ; rigPasses=$(( rigPasses + 1 ))
	else
		printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFails=$(( rigFails + 1 ))
	fi
}

rigMemberAt(){ ## workspace, member -- that member set up there: its files, its view link, its row in the machine's index
	local atHome="$rigWork/$1/source/myx/pkg/skillset/$2" atView="$rigWork/$1/.local/agents/members"
	mkdir -p "$atHome" "$atView"
	printf -- '---\nmaintainers: rig\n---\nrig identity\n' > "$atHome/$2.basic.md"
	printf '# rig armed\n' > "$atHome/$2.armed.md"
	printf -- '---\nname: %s\n---\n\n# %s, set up in %s\n' "$2" "$2" "$1" > "$atHome/SKILL.md"
	ln -sfn "$atHome" "$atView/$2"
	printf '%s\t%s\tsource-symlink\tmyx/pkg/skillset/%s\t%s\n' "$2" "$rigWork/$1" "$2" "$atHome" >> "$rigIndexFile"
}
rigSettings(){ ## whose, system... -- the settings of those systems, each value named after whose it is
	local setWhose="$1" setLow setSystem setPrefix="" ; shift
	setLow="$( printf '%s' "$setWhose" | LC_ALL=C tr 'ABCDEFGHIJKLMNOPQRSTUVWXYZ' 'abcdefghijklmnopqrstuvwxyz' )"
	## A client holds Slack, Google, Jira and Confluence of the other organisation under CLIENT_ keys, as AgentsClientSidesCheck seeds them; mail and Trello, and every member that is no client, keep their plain names.
	case "$setWhose" in NRT*) setPrefix=CLIENT_ ;; esac
	for setSystem in "$@" ; do
		case "$setSystem" in
			SLACK) printf '%s\n' "${setPrefix}SLACK_USER_TOKEN=rig-user-token-$setWhose" "${setPrefix}SLACK_WORKSPACE_DOMAIN=$setLow.slack.invalid" ;;
			## The member's own Slack, under the plain names, which the borrowing reads and the client's other organisation never uses.
			OWNSLACK) printf '%s\n' "SLACK_USER_TOKEN=rig-user-token-$setWhose" "SLACK_WORKSPACE_DOMAIN=$setLow.slack.invalid" 'SLACK_CONVERSATIONS=CNRT00001' ;;
			SLACKTEAM) printf '%s\n' "SLACK_BOT_TOKEN=rig-bot-token-$setWhose" "SLACK_WORKSPACE_DOMAIN=$setLow.slack.invalid" 'SLACK_CHANNEL_MAGIC_TEAM=CTEAM0001' 'SLACK_CHANNEL_HUMAN_OWNER=UTEAMOWNER' 'SLACK_CHANNEL_EVENT_TRACK=CTEAMTRCK' 'SLACK_CHANNEL_EVENT_ALERT=CTEAMALRT' ;;
			EMAIL) printf '%s\n' "EMAIL_IMAP_HOST=imap-$setLow.invalid" "EMAIL_SMTP_HOST=smtp-$setLow.invalid" 'EMAIL_SMTP_PORT=587' "EMAIL_USER=us@$setLow.invalid" "EMAIL_APP_PASSWORD=rig-mail-secret-$setWhose" ;;
			TRELLO) printf '%s\n' "TRELLO_KEY=rig-trello-key-$setWhose" "TRELLO_TOKEN=rig-trello-secret-$setWhose" ;;
			GOOGLE) printf '%s\n' "${setPrefix}GOOGLE_CLIENT_ID=rig-google-client-$setWhose" "${setPrefix}GOOGLE_CLIENT_SECRET=rig-google-secret-$setWhose" "${setPrefix}GOOGLE_REFRESH_TOKEN=rig-google-refresh-$setWhose" ;;
			JIRA) printf '%s\n' "${setPrefix}JIRA_SITE=jira-$setLow.invalid" "${setPrefix}JIRA_USER=us@$setLow.invalid" "${setPrefix}JIRA_API_TOKEN=rig-jira-secret-$setWhose" ;;
			CONFLUENCE) printf '%s\n' "${setPrefix}CONFLUENCE_SITE=confluence-$setLow.invalid" "${setPrefix}CONFLUENCE_USER=us@$setLow.invalid" "${setPrefix}CONFLUENCE_API_TOKEN=rig-confluence-secret-$setWhose" ;;
		esac
	done
}
rigScopeOf(){ ## workspace, member -- that member's scope file in that workspace, its lines on stdin
	mkdir -p "$rigWork/$1/.local/.agents"
	cat > "$rigWork/$1/.local/.agents/$2.agent.env"
}
rigWorld(){ ## -- a fresh machine: this workspace holds nothing for the client
	rm -rf "$rigWork" "$rigHome"
	mkdir -p "${rigIndexFile%/*}" ; : > "$rigIndexFile"
	local wsName memberName
	for wsName in ws-here ws-there ; do mkdir -p "$rigWork/$wsName/.local/.agents" "$rigWork/$wsName/.local/agents/members" ; done
	for memberName in magic-team human-owner magic-coordinator keeper-here ; do rigMemberAt ws-here "$memberName" ; done
	for memberName in magic-team client-nrt keeper-there ; do rigMemberAt ws-there "$memberName" ; done
	printf '%s\n' "$rigWork/ws-here" "$rigWork/ws-there" > "$rigHome/.agents/magic-team/known-workspaces.registry"
	rigSettings TEAMHERE SLACKTEAM EMAIL TRELLO GOOGLE JIRA CONFLUENCE | rigScopeOf ws-here magic-team
	rigSettings TEAMTHERE SLACKTEAM EMAIL TRELLO GOOGLE JIRA CONFLUENCE | rigScopeOf ws-there magic-team
	rigSettings NRTTHERE SLACK OWNSLACK EMAIL TRELLO GOOGLE JIRA CONFLUENCE | rigScopeOf ws-there client-nrt
	## a member that is no client, set up in the other workspace too: the fallback is any invited member's
	rigSettings KTHERE OWNSLACK | rigScopeOf ws-there keeper-there
	rm -f "$rigWork/ws-here/.local/.agents/client-nrt.agent.env" "$rigWork/ws-here/.local/.agents/keeper-there.agent.env"
}
rigRun(){ ## args... -- one dispatcher call from ws-here, the call logs emptied first; stdout in out, stderr in err, its status returned
	: > "$rigTmp/calls" ; : > "$rigTmp/envs"
	( cd "$rigWork/ws-here" && env -i MDAT_COMMS_READER=off HOME="$rigHome" PATH="$PATH" MMDAPP="$rigWork/ws-here" MDLT_ORIGIN="$MDLT_ORIGIN" MDLT_OPTION="--run-from-path $MDLT_ORIGIN" RIG_SCENARIO="$rigTmp" RIG_REAL_PYTHON3="$rigRealPython" \
		bash "$rigTool" "$@" ) > "$rigTmp/out" 2> "$rigTmp/err" < /dev/null
}
rigHoldingLines(){ ## file, fixed text -- how many lines hold it
	grep -c -F -- "$2" "$1" 2> /dev/null || :
}
rigLines(){ ## file -- how many lines it has
	awk 'END { print NR + 0 ; }' "$1" 2> /dev/null
}
rigCalls(){ ## -- the calls of the last run, in their order, joined by "; "
	awk '{ printf "%s%s", ( NR > 1 ? "; " : "" ), $0 ; }' "$rigTmp/calls"
}
rigFrom(){ ## whose -- how many calls of the last run carried a setting of that owner
	LC_ALL=C grep -c -i -F -- "$1" "$rigTmp/calls" || :
}

rigTreeSum(){ ## workspace -- one checksum over every file under its .local
	( cd "$rigWork/$1" && find .local -type f -exec cksum {} + | LC_ALL=C sort | cksum )
}
rigHeldHere(){ ## -- how many settings of any system this workspace's scope of the client holds
	local heldFile="$rigWork/ws-here/.local/.agents/client-nrt.agent.env"
	[ -f "$heldFile" ] || { echo 0 ; return 0 ; }
	grep -c -E '^(CLIENT_)?(SLACK|EMAIL|JIRA|CONFLUENCE|TRELLO|GOOGLE)_' "$heldFile" || :
}
rigSaid(){ ## -- how many lines of the last run say a member's own settings are read from another workspace
	rigHoldingLines "$rigTmp/err" "holds no settings of its own in"
}
rigSaidFor(){ ## operation, the systems named -- how many lines of the last run are the one line of the fallback, whole, for a client: the systems, both workspaces, and the side that reads them
	local saidTool=DistroAgentsTools
	case "$1" in --email-*) saidTool=DistroAgentsMail ;; --trello-*) saidTool=DistroAgentsTrello ;; --google-*) saidTool=DistroAgentsGoogle ;; --jira-*|--confluence-*) saidTool=DistroAgentsAtlassian ;; --slack-*) saidTool=DistroAgentsSlack ;; esac
	rigHoldingLines "$rigTmp/err" "# $saidTool $1: member 'client-nrt' holds no settings of its own in $rigWork/ws-here for $2 -- each is read from $rigWork/ws-there, the workspace it is set up in, and only where the operation reaches the other organisation"
}
rigEnded(){ ## -- how many lines of the last run say a system is read here alone from now on
	rigHoldingLines "$rigTmp/err" "settings are read here alone from now on"
}
rigEndedFor(){ ## member, the key written, its system's prefix, the names no longer read -- how many lines of the last run are the one line of a write that ends a borrowing, whole
	rigHoldingLines "$rigTmp/err" "# DistroAgentsTools --agents-config-option: member '$1' now holds $2 in $rigWork/ws-here, so its $3* settings are read here alone from now on -- no longer read from $rigWork/ws-there, the workspace it is set up in: $4"
}
rigBegun(){ ## -- how many lines of the last run say a system is read from the other workspace from now on
	rigHoldingLines "$rigTmp/err" "settings are read from $rigWork/ws-there, the workspace it is set up in, from now on"
}
rigBegunFor(){ ## member, the key deleted, its system's prefix, the side said for a client (may be empty), the names read from now on -- how many lines of the last run are the one line of a delete that begins a borrowing, whole
	rigHoldingLines "$rigTmp/err" "# DistroAgentsTools --agents-config-option: member '$1' holds no $3* setting in $rigWork/ws-here now that $2 is deleted, so its $3* settings are read from $rigWork/ws-there, the workspace it is set up in, from now on$4: $5"
}
rigKeyHere(){ ## member, key -- how many lines of that member's scope in this workspace set that key
	LC_ALL=C grep -c -e "^$2=" "$rigWork/ws-here/.local/.agents/$1.agent.env" 2> /dev/null || :
}
rigTeams(){ ## -- how many calls of the last run carried a setting of either workspace's own team
	LC_ALL=C grep -c -i -E 'TEAMHERE|TEAMTHERE' "$rigTmp/calls" || :
}
## One --client-* operation of each system, and the call it makes for an owner of the settings: <operation and arguments>|<the calls, with WHOSE and whose where the owner's name stands>
rigOps=(
	'--client-comms-slack-read client-nrt CNRT00001 --oldest 1|slack conversations.history rig-user-token-WHOSE'
	'--client-comms-email-check client-nrt|imap imap-whose.invalid us@whose.invalid STATUS INBOX (UNSEEN); imap imap-whose.invalid us@whose.invalid UID SEARCH UNSEEN'
	'--client-comms-jira-board-list client-nrt|http jira-whose.invalid us@whose.invalid'
	'--client-comms-confluence-space-list client-nrt|http confluence-whose.invalid us@whose.invalid'
	'--client-comms-trello-whoami client-nrt|trello members/me rig-trello-key-WHOSE'
	'--client-comms-google-whoami client-nrt|google whoami rig-google-client-WHOSE'
)
## The line names a system by its plain key prefix: the CLIENT_ keys of Slack, Jira, Confluence and Google are not named by it.
rigAll='SLACK_*, EMAIL_*, TRELLO_*'
rigWant(){ ## an entry of rigOps, the owner in capitals -- the calls that entry makes with that owner's settings
	local wantText="${1#*|}" wantLow
	wantLow="$( printf '%s' "$2" | LC_ALL=C tr 'ABCDEFGHIJKLMNOPQRSTUVWXYZ' 'abcdefghijklmnopqrstuvwxyz' )"
	wantText="${wantText//WHOSE/$2}"
	printf '%s' "${wantText//whose/$wantLow}"
}

rigWorld
rigRun --agents-config-option client-nrt --select TRELLO_KEY && rigRc=0 || rigRc=$?
[ "$rigRc" = 0 ] && [ "$( cat "$rigTmp/out" )" = "rig-trello-key-NRTTHERE" ] || rigRefuse "the baseline read of a setting this workspace holds none of did not answer from the workspace the client is set up in, so no row below would be measured: rc=$rigRc [$( cat "$rigTmp/out" )] $( LC_ALL=C grep -m1 -E 'ERROR|WARNING' "$rigTmp/err" )"
[ -d "$rigWork/ws-there/.local/agents/members/client-nrt" ] && [ ! -e "$rigWork/ws-here/.local/agents/members/client-nrt" ] && [ "$( rigHeldHere )" = 0 ] || rigRefuse "the fixture does not hold client-nrt, and its settings, in the other workspace only, so no row below would show a borrowed setting"

echo "-- 1. this workspace holds none of a system for the client: mail and Trello (plain keys) are read from the workspace the client is set up in, the CLIENT_ keys of Slack, Jira, Confluence and Google are not --"
rigSumThere="$( rigTreeSum ws-there )"
for rigOp in "${rigOps[@]}" ; do
	rigCmd="${rigOp%%|*}"
	rigRun ${rigCmd%% *} --team-member ${rigCmd#* } && rigRc=0 || rigRc=$?
	case "${rigOp%% *}" in
		--client-comms-email-check|--client-comms-trello-whoami)
			rigAssert "${rigOp%% *} reaches the other organisation with the settings the client holds where it is set up" "$rigRc $( rigCalls )" "0 $( rigWant "$rigOp" NRTTHERE )" ;;
		*)
			rigAssert "${rigOp%% *} reads no CLIENT_ setting of the workspace the client is set up in: it makes no call and uses nothing of that workspace" "$( [ "$rigRc" != 0 ] && printf refused || printf ran ) $( rigLines "$rigTmp/calls" ) $( rigFrom NRTTHERE )" "refused 0 0" ;;
	esac
	rigAssert "and says so in the one line, once: each system by its key prefix, both workspaces, and the side that reads them" "$( rigSaid ) $( rigSaidFor "${rigOp%% *}" "$rigAll" )" "1 1"
	rigAssert "no call carried a setting of either workspace's own team" "$( rigTeams )" 0
done
rigRun --client-comms-trello-whoami --team-member client-nrt && rigRc=0 || rigRc=$?
rigAssert "the call itself is made from the workspace everything is run from: only the settings are read from the other" "$( awk '{ print $2 ; exit ; }' "$rigTmp/envs" )" "MMDAPP=$rigWork/ws-here"
rigAssert "the workspace the client is set up in is only read: nothing is written under its .local" "$( rigTreeSum ws-there )" "$rigSumThere"
rigAssert "and nothing of those systems is written into this workspace's scope of the client" "$( rigHeldHere )" 0

echo "-- 2. this workspace holds the system: it is read here, and nothing is borrowed --"
rigSettings NRTHERE SLACK OWNSLACK EMAIL TRELLO GOOGLE JIRA CONFLUENCE | rigScopeOf ws-here client-nrt
for rigOp in "${rigOps[@]}" ; do
	rigCmd="${rigOp%%|*}"
	rigRun ${rigCmd%% *} --team-member ${rigCmd#* } && rigRc=0 || rigRc=$?
	rigAssert "${rigOp%% *} with the system held here uses what this workspace holds, and nothing is said of another" "$rigRc $( rigCalls ) $( rigSaid ) $( rigFrom NRTTHERE )" "0 $( rigWant "$rigOp" NRTHERE ) 0 0"
done
rigSettings NRTHERE SLACK OWNSLACK EMAIL | rigScopeOf ws-here client-nrt
rigRun --client-comms-email-check --team-member client-nrt && rigRc=0 || rigRc=$?
rigAssert "system by system: mail held here is read here, and the line names only the systems this workspace holds none of" "$rigRc $( rigFrom NRTHERE ) $( rigFrom NRTTHERE ) $( rigSaidFor --client-comms-email-check 'TRELLO_*' )" "0 2 0 1"
rigRun --client-comms-trello-whoami --team-member client-nrt && rigRc=0 || rigRc=$?
rigAssert "while Trello, of which this workspace holds none, is still read from the workspace the client is set up in" "$rigRc $( rigCalls )" "0 trello members/me rig-trello-key-NRTTHERE"

echo "-- 3. one setting of a system held here, and that system is read here alone: no credential is put together from two workspaces --"
printf '%s\n' 'CLIENT_SLACK_WORKSPACE_DOMAIN=nrthere.slack.invalid' 'SLACK_CONVERSATIONS=CHERE0001' 'EMAIL_USER=us@nrthere.invalid' 'CLIENT_JIRA_SITE=jira-nrthere.invalid' 'CLIENT_CONFLUENCE_SITE=confluence-nrthere.invalid' 'TRELLO_KEY=rig-trello-key-NRTHERE' 'CLIENT_GOOGLE_CLIENT_ID=rig-google-client-NRTHERE' | rigScopeOf ws-here client-nrt
for rigOp in "${rigOps[@]}" ; do
	## A conversation not read before: one read in section 2 is served from the comms cache, which asks for no token.
	rigCmd="${rigOp%%|*}" ; rigCmd="${rigCmd//CNRT00001/CNRT00003}"
	rigRun ${rigCmd%% *} --team-member ${rigCmd#* } && rigRc=0 || rigRc=$?
	rigAssert "${rigOp%% *} with one setting of its system held here makes no call: the rest is not taken from the other workspace, nor from a team" "$( [ "$rigRc" != 0 ] && printf refused || printf ran ) $( rigLines "$rigTmp/calls" ) $( rigSaid )" "refused 0 0"
done
rigRun --client-comms-email-check --team-member client-nrt && rigRc=0 || rigRc=$?
rigAssert "mail says which settings this scope lacks, as for any member" "$rigRc $( rigHoldingLines "$rigTmp/err" "EMAIL_IMAP_HOST/EMAIL_USER/EMAIL_APP_PASSWORD not fully set in client-nrt's own scope" )" "1 1"
rigRun --client-comms-jira-board-list --team-member client-nrt && rigRc=0 || rigRc=$?
rigAssert "and Jira names the two it lacks here, though the other workspace holds them" "$rigRc $( rigHoldingLines "$rigTmp/err" 'CLIENT_JIRA_USER/CLIENT_JIRA_API_TOKEN missing' )" "6 1"

echo "-- 4. the team's own settings are never borrowed, and never stand in for the client's --"
rigWorld
rigSettings NRTTHERE TRELLO GOOGLE JIRA CONFLUENCE | rigScopeOf ws-there client-nrt
rigRun --client-comms-slack-read --team-member client-nrt CNRT00001 --oldest 1 && rigRc=0 || rigRc=$?
rigAssert "a client that holds no Slack settings in either workspace reads nothing: neither team's bot stands in on the side of the other organisation" "$( [ "$rigRc" != 0 ] && printf refused || printf ran ) $( rigLines "$rigTmp/calls" ) $( rigHoldingLines "$rigTmp/err" "where only the settings client-nrt itself holds are read, never the team’s" )" "refused 0 1"
rigRun --client-comms-email-check --team-member client-nrt && rigRc=0 || rigRc=$?
rigAssert "nor a mailbox: neither team's is read in place of the one the client lacks" "$rigRc $( rigLines "$rigTmp/calls" ) $( rigHoldingLines "$rigTmp/err" "not fully set in client-nrt's own scope" )" "1 0 1"
rigWorld
rigSettings TEAMHERE SLACKTEAM EMAIL TRELLO GOOGLE JIRA CONFLUENCE | LC_ALL=C grep -v '^SLACK_BOT_TOKEN=' | rigScopeOf ws-here magic-team
rigRun --slack-read --team-member client-nrt magic-team --oldest 1 && rigRc=0 || rigRc=$?
rigAssert "our own side without our team's bot here is refused: the other workspace's team is not borrowed, and the client's own token is not used for our side" "$( [ "$rigRc" != 0 ] && printf refused || printf ran ) $( rigLines "$rigTmp/calls" )" "refused 0"
rigRun --slack-read --team-member keeper-here magic-team --oldest 1 && rigRc=0 || rigRc=$?
rigAssert "control: the same for a member of our own team" "$( [ "$rigRc" != 0 ] && printf refused || printf ran ) $( rigLines "$rigTmp/calls" )" "refused 0"
rigRun --agents-config-option magic-team --select SLACK_BOT_TOKEN && rigRc=0 || rigRc=$?
rigAssert "control: the team's scope here answers none for it, and nothing is said of another workspace" "$rigRc [$( cat "$rigTmp/out" )] $( rigSaid )" "0 [] 0"

echo "-- 5. a --member-* operation of the client is our own side: nothing of the client's is borrowed for it --"
rigWorld
for rigOp in '--email-check --team-member client-nrt|mail|1' '--trello-whoami --team-member client-nrt|Trello|1' '--google-whoami --team-member client-nrt|Google|1' '--jira-board-list --team-member client-nrt|Jira|6' '--confluence-space-list --team-member client-nrt|Confluence|6' ; do
	rigName="${rigOp%% *}" ; rigWord="${rigOp#*|}" ; rigWord="${rigWord%|*}"
	rigRun ${rigOp%%|*} && rigRc=0 || rigRc=$?
	rigAssert "$rigName makes no call and says the client holds no $rigWord settings on our side, though the workspace it is set up in holds them" "$rigRc $( rigLines "$rigTmp/calls" ) $( rigHoldingLines "$rigTmp/err" "$rigName: client-nrt has no $rigWord settings on our own organisation’s side: what it holds is the other organisation’s. For the other organisation use --client-comms-${rigName#--}." )" "${rigOp##*|} 0 1"
	rigAssert "and the line of the fallback, said before the side is known, does not say they are read for it: only where the operation reaches the other organisation" "$( rigSaid ) $( rigSaidFor "$rigName" "$rigAll" )" "1 1"
done
rigRun --slack-read --team-member client-nrt magic-team --oldest 1 && rigRc=0 || rigRc=$?
rigAssert "its Slack read of our team's conversation is our team's bot, held here: the token the client holds where it is set up is not used" "$rigRc $( rigCalls )" "0 slack conversations.history rig-bot-token-TEAMHERE"
rigRun --slack-read --team-member client-nrt client:CNRT00001 --oldest 1 && rigRc=0 || rigRc=$?
rigAssert "control: the same operation with a client: address reaches the other organisation, and there the CLIENT_ token held where the client is set up is not read" "$( [ "$rigRc" != 0 ] && printf refused || printf ran ) $( rigLines "$rigTmp/calls" ) $( rigFrom NRTTHERE )" "refused 0 0"
rigRun --email-check --team-member keeper-here && rigRc=0 || rigRc=$?
rigAssert "control: a member of our own team that holds no mailbox is told its scope is not set: nothing is borrowed and nothing said for a member set up here" "$rigRc $( rigLines "$rigTmp/calls" ) $( rigHoldingLines "$rigTmp/err" "not fully set in keeper-here's own scope" ) $( rigSaid )" "1 0 1 0"
rigAssert "across this whole section nothing of those systems was written into this workspace's scope of the client" "$( rigHeldHere )" 0

echo "-- 6. the client's own sweep, and the coordinator acting as the client, read the borrowed systems whole and leave this workspace's scope as it was --"
rigWorld
rigSumThere="$( rigTreeSum ws-there )"
for rigPass in first second ; do
	rigRun --intern-op-client-sweep-input-scan client-nrt && rigRc=0 || rigRc=$?
	## Inside the source's TTL the second sweep is served from the first's Trello notes; the mailbox answered nothing, so is asked again.
	rigAssert "the $rigPass sweep reads Slack as the account of the borrowed token, the mailbox and the Trello account the client holds where it is set up (Trello once: the second is served from its notes)" "$( rigHoldingLines "$rigTmp/out" 'identity: slack URIGNRTTHERE (config: client-nrt)' ) $( rigHoldingLines "$rigTmp/out" 'holds no Slack credentials of its own' ) $( rigHoldingLines "$rigTmp/calls" 'imap-sweep imap-nrtthere.invalid us@nrtthere.invalid' ) $( rigHoldingLines "$rigTmp/calls" 'trello members/me/notifications rig-trello-key-NRTTHERE' ) $( rigTeams )" "1 0 1 $( [ "$rigPass" = first ] && printf 1 || printf 0 ) 0"
	## A client's workspace is resolved from its CLIENT_ token, which is never read from the other workspace: the check warns, and persists nothing.
rigAssert "its check of the settings resolves no Slack workspace from the other workspace's CLIENT_ token: it warns that this scope holds no token of its own" "$( rigHoldingLines "$rigTmp/out" 'SLACK_WORKSPACE_DOMAIN: WARN' ) $( rigHoldingLines "$rigTmp/out" 'resolved rig.invalid' )" "1 0"
	rigAssert "so nothing of those systems is written into this workspace's scope of the client, which one setting would cut off from the rest" "$( rigHeldHere )" 0
done
rigAssert "and the workspace the client is set up in is only read by both" "$( rigTreeSum ws-there )" "$rigSumThere"
rigRun --client-comms-slack-read --team-member client-nrt CNRT00001 --oldest 1 && rigRc=0 || rigRc=$?
rigAssert "after the sweeps the client's CLIENT_ Slack of the workspace it is set up in is still not read" "$( [ "$rigRc" != 0 ] && printf refused || printf ran ) $( rigLines "$rigTmp/calls" ) $( rigFrom NRTTHERE )" "refused 0 0"
rigRun --client-operation-run magic-coordinator --client-comms-email-mark-seen client-nrt 41 && rigRc=0 || rigRc=$?
rigAssert "magic-coordinator's own operation, run as the client, marks a message in the mailbox the client holds where it is set up, and says once which settings are read from there" "$rigRc $( awk '{ print $1, $2, $3, $4, $5 ; }' "$rigTmp/calls" ) $( rigHoldingLines "$rigTmp/err" "holds no settings of its own in" )" "0 imap imap-nrtthere.invalid us@nrtthere.invalid UID STORE 1"
rigSettings NRTHERE SLACK OWNSLACK EMAIL TRELLO | rigScopeOf ws-here client-nrt
rigRun --intern-op-client-sweep-input-scan client-nrt && rigRc=0 || rigRc=$?
rigAssert "control: where this workspace holds the client's Slack settings, the sweep reads them and persists the workspace it resolved here, as before" "$( rigHoldingLines "$rigTmp/out" 'identity: slack URIGNRTHERE (config: client-nrt)' ) $( rigHoldingLines "$rigTmp/out" 'SLACK_WORKSPACE_DOMAIN: OK (resolved rig.invalid)' ) $( rigHoldingLines "$rigWork/ws-here/.local/.agents/client-nrt.agent.env" 'SLACK_WORKSPACE_DOMAIN=rig.invalid' ) $( rigFrom NRTTHERE )" "1 1 1 0"

echo "-- 7. a setting a person writes here ends the borrowing of its system, and the tooling says so in one line, by names only --"
rigWorld
rigSumThere="$( rigTreeSum ws-there )"
rigRun --agents-config-option client-nrt --upsert SLACK_WORKSPACE_DOMAIN nrthere.slack.invalid && rigRc=0 || rigRc=$?
rigAssert "the write is made as it always was: here, and nothing under the workspace the client is set up in" "$rigRc $( rigKeyHere client-nrt SLACK_WORKSPACE_DOMAIN ) $( [ "$( rigTreeSum ws-there )" = "$rigSumThere" ] && printf untouched || printf written )" "0 1 untouched"
rigAssert "and the tooling says in one line that Slack is read here alone from now on, and which settings of it, held in the other workspace, are no longer read" "$( rigEnded ) $( rigEndedFor client-nrt SLACK_WORKSPACE_DOMAIN SLACK_ 'SLACK_USER_TOKEN, SLACK_CONVERSATIONS' )" "1 1"
rigAssert "by their names only: no value of the other workspace's is in anything the write said" "$( cat "$rigTmp/err" "$rigTmp/out" | grep -c -e 'rig-user-token-NRTTHERE' -e 'CNRT00001' -e 'nrtthere' || : )" 0
rigRun --intern-op-client-sweep-input-scan client-nrt && rigRc=0 || rigRc=$?
rigAssert "what the line says holds: the sweep of the client's Slack finds no token here now, and the other workspace's is not used" "$( rigHoldingLines "$rigTmp/out" 'identity: slack URIGNRTTHERE (config: client-nrt)' )" 0
rigRun --agents-config-option client-nrt --upsert SLACK_CONVERSATIONS CHERE0009 && rigRc=0 || rigRc=$?
rigAssert "a further setting of a system already held here says nothing: nothing changes hands" "$rigRc $( rigKeyHere client-nrt SLACK_CONVERSATIONS ) $( rigEnded )" "0 1 0"
: > "$rigTmp/calls" ; : > "$rigTmp/envs"
( cd "$rigWork/ws-here" && printf '%s' 'rig-mail-secret-NRTHERE' | env -i MDAT_COMMS_READER=off HOME="$rigHome" PATH="$PATH" MMDAPP="$rigWork/ws-here" MDLT_ORIGIN="$MDLT_ORIGIN" MDLT_OPTION="--run-from-path $MDLT_ORIGIN" RIG_SCENARIO="$rigTmp" RIG_REAL_PYTHON3="$rigRealPython" \
	bash "$rigTool" --agents-config-option client-nrt --upsert-from-stdin EMAIL_APP_PASSWORD ) > "$rigTmp/out" 2> "$rigTmp/err" && rigRc=0 || rigRc=$?
rigAssert "a setting written from stdin is the same: mail is read here alone from now on, the other workspace's mail settings named, and neither value shown" "$rigRc $( rigKeyHere client-nrt EMAIL_APP_PASSWORD ) $( rigEndedFor client-nrt EMAIL_APP_PASSWORD EMAIL_ 'EMAIL_IMAP_HOST, EMAIL_SMTP_HOST, EMAIL_SMTP_PORT, EMAIL_USER' ) $( cat "$rigTmp/err" "$rigTmp/out" | grep -c -e 'rig-mail-secret' -e 'nrtthere' || : )" "0 1 1 0"
rigRun --agents-config-option client-nrt --upsert-if TRELLO_KEY rig-trello-key-NRTHERE rig-not-the-value-held && rigRc=0 || rigRc=$?
rigAssert "a conditional write that writes nothing ends no borrowing and says nothing" "$rigRc $( rigKeyHere client-nrt TRELLO_KEY ) $( rigEnded )" "0 0 0"
rigRun --agents-config-option client-nrt --select TRELLO_KEY && rigRc=0 || rigRc=$?
rigAssert "so Trello is still read from the workspace the client is set up in" "$rigRc [$( cat "$rigTmp/out" )]" "0 [rig-trello-key-NRTTHERE]"
rigRun --agents-config-option client-nrt --upsert RIG_NOTE kept-here && rigRc=0 || rigRc=$?
rigAssert "a key that is no system's is written here and says nothing: it was never read from there" "$rigRc $( rigKeyHere client-nrt RIG_NOTE ) $( rigEnded )" "0 1 0"
printf '%s\n' 'GOOGLE_CLIENT_ID=rig-google-client-NRTTHERE' >> "$rigWork/ws-there/.local/.agents/client-nrt.agent.env.new" ; LC_ALL=C grep -v '^GOOGLE_' "$rigWork/ws-there/.local/.agents/client-nrt.agent.env" >> "$rigWork/ws-there/.local/.agents/client-nrt.agent.env.new" ; mv -f "$rigWork/ws-there/.local/.agents/client-nrt.agent.env.new" "$rigWork/ws-there/.local/.agents/client-nrt.agent.env"
rigRun --agents-config-option client-nrt --upsert GOOGLE_CLIENT_ID rig-google-client-NRTHERE && rigRc=0 || rigRc=$?
rigAssert "where the other workspace holds no other setting of that system, the write replaces all there was to read, and nothing is said" "$rigRc $( rigKeyHere client-nrt GOOGLE_CLIENT_ID ) $( rigEnded )" "0 1 0"
rigRun --agents-config-option keeper-there --upsert SLACK_WORKSPACE_DOMAIN khere.slack.invalid && rigRc=0 || rigRc=$?
rigAssert "it is any invited member's line, not a client's alone" "$rigRc $( rigEnded ) $( rigEndedFor keeper-there SLACK_WORKSPACE_DOMAIN SLACK_ 'SLACK_USER_TOKEN, SLACK_CONVERSATIONS' )" "0 1 1"
rigRun --agents-config-option keeper-here --upsert SLACK_USER_TOKEN rig-user-token-KHERE && rigRc=0 || rigRc=$?
rigAssert "control: a member set up here borrows nothing, so its first setting of a system says nothing" "$rigRc $( rigKeyHere keeper-here SLACK_USER_TOKEN ) $( rigEnded )" "0 1 0"
rigRun --agents-config-option magic-team --upsert JIRA_SITE jira-teamhere-new.invalid && rigRc=0 || rigRc=$?
rigAssert "control: nor does a write to the team's own scope" "$rigRc $( rigEnded )" "0 0"

echo "-- 8. deleting the last setting of a system held here begins its borrowing again, and the mirror of that line says so, by names only --"
rigWorld
rigSettings NRTHERE OWNSLACK | rigScopeOf ws-here client-nrt
rigSumThere="$( rigTreeSum ws-there )"
rigSlackNames='SLACK_USER_TOKEN, SLACK_WORKSPACE_DOMAIN, SLACK_CONVERSATIONS'
rigRun --agents-config-option client-nrt --delete SLACK_CONVERSATIONS && rigRc=0 || rigRc=$?
rigAssert "a setting deleted while others of its system stay here says nothing: the system is still this workspace's" "$rigRc $( rigKeyHere client-nrt SLACK_CONVERSATIONS ) $( rigBegun )" "0 0 0"
rigRun --agents-config-option client-nrt --delete-if SLACK_WORKSPACE_DOMAIN rig-not-the-value-held && rigRc=0 || rigRc=$?
rigAssert "a conditional delete that deletes nothing says nothing" "$rigRc $( rigKeyHere client-nrt SLACK_WORKSPACE_DOMAIN ) $( rigBegun )" "0 1 0"
rigRun --agents-config-option client-nrt --delete SLACK_WORKSPACE_DOMAIN && rigRc=0 || rigRc=$?
rigAssert "nor the next to last" "$rigRc $( rigHeldHere ) $( rigBegun )" "0 1 0"
rigRun --agents-config-option client-nrt --delete-if SLACK_USER_TOKEN rig-user-token-NRTHERE && rigRc=0 || rigRc=$?
rigAssert "the delete of the last one is made as it always was: here, and nothing under the workspace the client is set up in" "$rigRc $( rigHeldHere ) $( [ "$( rigTreeSum ws-there )" = "$rigSumThere" ] && printf untouched || printf written )" "0 0 untouched"
rigAssert "and the tooling says in one line that Slack is read from the other workspace from now on, on which side for a client, and which settings those are" "$( rigBegun ) $( rigBegunFor client-nrt SLACK_USER_TOKEN SLACK_ ', and only where the operation reaches the other organisation' "$rigSlackNames" )" "1 1"
rigAssert "by their names only: no value of either workspace's is in anything the delete said" "$( cat "$rigTmp/err" "$rigTmp/out" | LC_ALL=C grep -c -i -e 'rig-user-token' -e 'CNRT00001' -e 'slack.invalid' || : )" 0
rigRun --intern-op-client-sweep-input-scan client-nrt && rigRc=0 || rigRc=$?
rigAssert "what the line says holds: the sweep of the client's Slack uses the token held where it is set up again" "$( rigHoldingLines "$rigTmp/out" 'identity: slack URIGNRTTHERE (config: client-nrt)' )" 1
printf '%s\n' 'SLACK_WORKSPACE_DOMAIN=khere.slack.invalid' | rigScopeOf ws-here keeper-there
rigRun --agents-config-option keeper-there --delete SLACK_WORKSPACE_DOMAIN && rigRc=0 || rigRc=$?
rigAssert "it is any invited member's line: one that is no client gets it with no side in it" "$rigRc $( rigBegun ) $( rigBegunFor keeper-there SLACK_WORKSPACE_DOMAIN SLACK_ '' "$rigSlackNames" )" "0 1 1"
printf '%s\n' 'GOOGLE_CLIENT_ID=rig-google-client-NRTHERE' 'RIG_NOTE=kept-here' | rigScopeOf ws-here client-nrt
LC_ALL=C grep -v '^GOOGLE_' "$rigWork/ws-there/.local/.agents/client-nrt.agent.env" > "$rigWork/ws-there/.local/.agents/client-nrt.agent.env.new" ; mv -f "$rigWork/ws-there/.local/.agents/client-nrt.agent.env.new" "$rigWork/ws-there/.local/.agents/client-nrt.agent.env"
rigRun --agents-config-option client-nrt --delete GOOGLE_CLIENT_ID && rigRc=0 || rigRc=$?
rigAssert "where the other workspace holds nothing of that system, there is nothing to read from it, and nothing is said" "$rigRc $( rigKeyHere client-nrt GOOGLE_CLIENT_ID ) $( rigBegun )" "0 0 0"
rigRun --agents-config-option client-nrt --delete RIG_NOTE && rigRc=0 || rigRc=$?
rigAssert "a key that is no system's is deleted and says nothing" "$rigRc $( rigKeyHere client-nrt RIG_NOTE ) $( rigBegun )" "0 0 0"
printf '%s\n' 'SLACK_USER_TOKEN=rig-user-token-KHERE' | rigScopeOf ws-here keeper-here
rigRun --agents-config-option keeper-here --delete SLACK_USER_TOKEN && rigRc=0 || rigRc=$?
rigAssert "control: a member set up here has nowhere else to read from, so its last setting of a system deleted says nothing" "$rigRc $( rigKeyHere keeper-here SLACK_USER_TOKEN ) $( rigBegun )" "0 0 0"
printf '%s\n' 'JIRA_SITE=jira-teamhere.invalid' | rigScopeOf ws-here magic-team
rigRun --agents-config-option magic-team --delete JIRA_SITE && rigRc=0 || rigRc=$?
rigAssert "control: nor does a delete in the team's own scope, which is never read from another workspace" "$rigRc $( rigBegun )" "0 0"

echo "-- 9. static --"
## The arm of --agents-config-option is found by the function that holds it, wherever its include lies.
rigConfigOptionFile="$( grep -l -E '^AgentsToolsConfigOption\(\)' "$rigHere"/*/*.include )"
[ -f "$rigConfigOptionFile" ] || rigRefuse "no one include of the package defines AgentsToolsConfigOption, so the static rows would read nothing: [$rigConfigOptionFile]"
rigAssert "the line of a delete is said where a setting is deleted, after the delete, which is the sibling package's own, unchanged" "$( awk '/--delete\|--delete-if\)/ { inArm = 1 ; } inArm && /LocalTools.Config.include/ && ! deleteRow { deleteRow = NR ; } inArm && /AgentsToolsMemberWorkspaceSettingsBorrowBegunSay "\$optionScope" "\$optionKey" "\$agentsConfigOptionElsewhere"/ && ! saidRow { saidRow = NR ; } END { print ( deleteRow && saidRow && deleteRow < saidRow ) ? "deleted-then-said" : "not" ; }' "$rigConfigOptionFile" )" deleted-then-said
rigAssert "the line of a write is said where a setting is written, after the write, and the write is the sibling package's own, unchanged" "$( awk '/--upsert\|--upsert-from-stdin\|--upsert-if\)/ { inArm = 1 ; } inArm && /LocalTools.Config.include/ && ! writeRow { writeRow = NR ; } inArm && /AgentsToolsMemberWorkspaceSettingsBorrowEndedSay "\$optionScope" "\$optionKey" "\$optionThere"/ && ! saidRow { saidRow = NR ; } END { print ( writeRow && saidRow && writeRow < saidRow ) ? "written-then-said" : "not" ; }' "$rigConfigOptionFile" )" written-then-said
rigAssert "the one place the tooling persists a setting it resolved asks first whether that scope's system is read from elsewhere" "$( awk '/AgentsToolsMemberWorkspaceSettingsConfigOptionElsewhere "\$callingMember" "\$resolveWorkspaceKey"/ && ! askRow { askRow = NR ; } /AgentsToolsConfigOption "\$callingMember" --upsert "\$resolveWorkspaceKey"/ && ! writeRow { writeRow = NR ; } END { print ( askRow && writeRow && askRow < writeRow ) ? "asked-first" : "not" ; }' "$rigHere"/*/AgentsTools.InternOpCheckConfigs.exec.include )" asked-first
## The preset repoint (AgentsToolsPresetRepoint) writes PRESET_EXTEND and SPAWN_TIER_* keys by a scope it was handed; those are no system's, so its line is left out.
rigAssert "and it is the only place the tooling writes a setting of a system by a scope it was handed" "$( cat "$rigHere"/*/*.include | LC_ALL=C grep -v '^[[:space:]]*#' | LC_ALL=C grep -v -F '"$repointKey"' | LC_ALL=C grep -c -E -e '(DistroAgentsTools --agents-config-option|AgentsToolsConfigOption) "\$[A-Za-z]+" --upsert "\$' || : )" 1
if [ "$rigFails" -ne 0 ] ; then
	echo "⛔ CLIENT SETTINGS FALLBACK CHECK FAILED: $rigFails of $(( rigPasses + rigFails )) assertion(s)" >&2 ; exit 1
fi
printf 'CLIENT_SETTINGS_FALLBACK: OK (%d assertions, offline)\n' "$rigPasses"
