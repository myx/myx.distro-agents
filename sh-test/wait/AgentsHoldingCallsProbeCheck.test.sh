#!/usr/bin/env bash
## Behavioural check on the held source `slack:holding-calls` (AgentsToolsMemberWaitHolding, sh-lib/wait/AgentsTools.MemberWaitHolding.decl.include, reached by the
## Slack probe). While the schedule holds, the coordinator's duty may be woken by two writers alone: the human-owner and a contact of the tier-admin tier or above.
## The source reads the team channel (the rows that name the member) and every direct conversation of the member, the owner's and the bot's, through the comms cache.
## Held, one probe round over stand-in conversations, offline; the hold's marker and the seen claim are written by their owners:
##   1. THE OWNER'S rows are handed over: his mention in the team channel, his message in his direct conversation, his message in the bot's.
##   2. A TIER-ADMIN CONTACT'S mention in the team channel is handed over.
##   3. REFUSING ROWS: a client's mention and a client's direct message, a member's mention, the bot's own post and the owner's team message that names nobody hand nothing over.
##   4. A MESSAGE KEPT AS SEEN is handed over no more: its claim stands in the seen store, and the row is gone.
##   5. WITH NO TIER-ADMIN CONTACT the admin's row is gone, so the contacts decide and no account is named in the code.
##   6. THE OWN POINTER: the round moves no pointer or tag of the duty that runs when the schedule does not hold (handed, handed-from, tags, mentions, dms).
##   7. A FRESH RIG, its identity cache empty, over the real identity directory: the owner's account comes from the settings and the member's own is resolved once.
##   8. A TEAM CHANNEL THAT DOES NOT RESOLVE is a failed part, so with every direct conversation unread the source is unread (rc 2); it is not kept, so the next round resolves it.
##   9. A PERSON PROBE WHOSE LOAD FAILS says unread (rc 2), never `not a person` (rc 1).
## Red before the change: the probe does not exist, so every row of 1 to 5 is empty; of 7, no row is handed over, the probe reading the two accounts from the cache alone.
set -u
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set}"
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigPkg="${RIG_PACKAGE:-$MDLT_ORIGIN/myx/myx.distro-agents}"
rigRefuse(){
	echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1
}
[ -f "$rigPkg/sh-lib/wait/AgentsTools.MemberWaitSlack.decl.include" ] || rigRefuse "the slack probe is not at the origin"
. "$rigPkg/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
. "$rigPkg/sh-test/check-fixtures/rig-owner-writes.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsHoldingCallsProbeCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
trap 'rm -rf -- "$rigTmp"' EXIT
rigWs="$rigTmp/ws" rigData="$rigTmp/data" rigHome="$rigTmp/home"
mkdir -p "$rigWs/.local/agents" "$rigHome" "$rigData" "$rigTmp/out" || exit 1
rigOwnerWs="$rigWs" rigOwnerData="$rigData" rigOwnerHome="$rigHome" rigOwnerOrigin="$MDLT_ORIGIN"
## The hold, by the schedule's setter: its marker holds the moment the hold began, the floor of the held source. Every row below is after it.
rigOwnerHoldSet on || rigRefuse "the hold could not be set by its owner"
rigNow="$( date +%s )"
## One message kept as seen already, by the seen reaction's own claim.
rigOwnerSeenMark magic-coordinator "DRIGOWN01:$(( rigNow + 10 )).000100" || rigRefuse "the seen claim could not be taken by its owner"

rigFails=0 rigPasses=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then
		printf '  PASS  %s\n' "$1" ; rigPasses=$(( rigPasses + 1 ))
	else
		printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFails=$(( rigFails + 1 ))
	fi
}
rigTree(){ ## the files under the rig workspace's .local, one a line, but the marker, the seen claims and the react log
	( cd "$rigWs/.local" && find . -type f 2> /dev/null | LC_ALL=C sort | LC_ALL=C grep -v -e '/holding$' -e '/seen/' -e 'comms-slack-react' -e '/magic-team.agent.env$' )
}

## One round of the probe: the Slack probe with the target the alias names, over the stand-in conversations. The admin ids are the contacts' stand-in.
rigRound(){ ## the admin ids the contacts hold, space separated, `fresh` for the real identity directory
	rm -f "$rigTmp/out"/*
	env -i HOME="$rigHome" PATH="$rigTmp/bin:/usr/bin:/bin:/usr/sbin:/sbin" MMDAPP="$rigWs" MDLT_ORIGIN="$MDLT_ORIGIN" RIG_ADMINS="$1" RIG_FRESH="${2:-}" RIG_OUT="$rigTmp/out" RIG_NOW="$rigNow" RIG_FAIL="${rigFail:-}" \
		MDAT_WORKSPACE_MODE=team-rig MDAT_DATA_ROOT="$rigData" MDAT_SKILLSET_ROOT="$rigTmp/skills" MDLT_OPTION="--run-from-path $MDLT_ORIGIN" RIG_SCENARIO="$rigTmp" bash -c '
		[ -z "$RIG_FRESH" ] || { . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-scripts/DistroAgentsTools.fn.sh" ; MDSC_CMD=rig ; }
		. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/wait/AgentsTools.MemberWaitSlack.decl.include" || exit 3
		## The gate of each file a stand-in below replaces: defined, so the probe’s guarded load leaves the stand-ins as they are.
		AgentsToolsContactsQuery(){ : ; } ; AgentsToolsCommsResolveTarget(){ : ; } ; AgentsToolsCoordinatorCommsSlack(){ : ; }
		if [ -z "$RIG_FRESH" ] ; then
			AgentsToolsSlackIdentities(){ : ; } ; AgentsToolsSlackIdentitiesCommsSlackMentionUserId(){ : ; }
			AgentsToolsSlackIdentitiesSlackIdentityId(){ case "$1" in human-owner) printf "URIGOWNER\n" ;; magic-coordinator) printf "URIGCOORD\n" ;; esac ; }
		fi
		AgentsToolsContactsQueryAdminIds(){ local rigId ; for rigId in $RIG_ADMINS ; do printf "%s\n" "$rigId" ; done ; }
		AgentsToolsCommsResolveTargetAddress(){
			[ "$RIG_FAIL" != channel ] || return 1
			[ "$RIG_FAIL" != channel-once ] || [ -f "$RIG_OUT/resolved" ] || { : > "$RIG_OUT/resolved" ; return 1 ; }
			printf "CHANNEL=CTEAMRIG\nTHREAD_TS=\n"
		}
		AgentsToolsCommsSlackConversationsRoster(){
			printf "CONV|identity=user|auth=URIGCOORD|id=DRIGOWN01|kind=im|counterparty=URIGOWNER|handle=o|counterparty-deleted=false|latest=-\n"
			printf "CONV|identity=user|auth=URIGCOORD|id=DRIGCLI01|kind=im|counterparty=URIGCLIENT|handle=c|counterparty-deleted=false|latest=-\n"
			printf "CONV|identity=bot|auth=UBOTRIG|id=DRIGBOT01|kind=im|counterparty=URIGOWNER|handle=o|counterparty-deleted=false|latest=-\n"
		}
		## The comms cache, as it stands: each conversation by its id.
		AgentsToolsMemberWaitSlackReadRendered(){
			local rigT="$RIG_NOW"
			[ "$RIG_FAIL" != channel ] || [ "$2" = magic-team ] || return 1
			case "$2" in
				magic-team) printf "%s\n" "$(( rigT + 1 )).000100 | URIGOWNER | <@URIGCOORD> owner asks" "$(( rigT + 2 )).000100 | URIGADMIN | <@URIGCOORD> admin asks" "$(( rigT + 3 )).000100 | URIGCLIENT | <@URIGCOORD> client asks" "$(( rigT + 4 )).000100 | URIGMEMBER | <@URIGCOORD> member asks" "$(( rigT + 5 )).000100 | URIGOWNER | owner names nobody" > "$5" ;;
				DRIGOWN01) printf "%s\n" "$(( rigT + 6 )).000100 | URIGOWNER | owner in his dm" "$(( rigT + 10 )).000100 | URIGOWNER | owner already seen" > "$5" ;;
				DRIGCLI01) printf "%s\n" "$(( rigT + 7 )).000100 | URIGCLIENT | client in a dm" > "$5" ;;
				DRIGBOT01) printf "%s\n" "$(( rigT + 8 )).000100 | URIGOWNER | owner in the bot dm" "$(( rigT + 9 )).000100 | UBOTRIG | bot own post" > "$5" ;;
				*) : > "$5" ;;
			esac
			return 0
		}
		if [ "$RIG_FAIL" = load ] ; then
			unset -f AgentsToolsCommsResolveTarget
			MDLT_ORIGIN="$RIG_OUT/no-such-origin" AgentsToolsMemberWaitSlackPerson magic-coordinator human-owner "$RIG_NOW" "$RIG_OUT/now" 2> "$RIG_OUT/err" || printf "rc=%s\n" "$?" > "$RIG_OUT/rc"
			exit 0
		fi
		[ "$RIG_FAIL" != channel-once ] || AgentsToolsMemberWaitSlack magic-coordinator holding-calls "$RIG_NOW" "$RIG_OUT/first" "" "" 2> /dev/null || :
		AgentsToolsMemberWaitSlack magic-coordinator holding-calls "$RIG_NOW" "$RIG_OUT/now" "" "" 2> "$RIG_OUT/err" || printf "rc=%s\n" "$?" > "$RIG_OUT/rc"
	' < /dev/null > /dev/null 2> "$rigTmp/round.err"
}
rigTs(){ ## the offsets from the round's start of the rows handed over, in order, space separated
	[ -f "$rigTmp/out/now" ] || { printf 'no-output'; return 0; }
	LC_ALL=C awk -v baseEpoch="$rigNow" '/^[0-9]+\.[0-9]+ \| / { split( $1, stampParts, "." ) ; printf "%s%d", ( printCount++ ? " " : "" ), stampParts[1] - baseEpoch ; }' "$rigTmp/out/now"
}

rigBefore="$( rigTree )"
echo "-- 1, 2, 3, 4. the owner and the admin are handed over, the others and the seen are not --"
rigRound "URIGADMIN"
rigAssert "the rows handed over, in order: owner, admin, owner dm, owner in the bot dm" "$( rigTs )" "1 2 6 8"
rigAssert "each conversation stands behind its own # in line" "$( grep -c '^# in ' "$rigTmp/out/now" 2> /dev/null || : )" "3"
echo "-- 5. control: no tier-admin contact, no admin row --"
rigRound ""
rigAssert "the admin's row is gone" "$( rigTs )" "1 6 8"
echo "-- 6. the own pointer: no file of the duty that runs when the schedule does not hold moved --"
rigAssert "the schedule's and the cache's files are as they were" "$( rigTree )" "$rigBefore"
echo "-- 7. a fresh rig: no identity is cached, the owner is set in the settings and the member has a token of its own --"
mkdir -p "$rigTmp/bin" "$rigTmp/skills" "$rigWs/.local/.agents" || exit 1
cp "$rigPkg/sh-test/check-fixtures/slack-mention-id-cache-check.curl.stub.sh" "$rigTmp/bin/curl" && chmod +x "$rigTmp/bin/curl" || rigRefuse "the fake curl is missing from the package"
printf 'SLACK_CHANNEL_HUMAN_OWNER=URIGOWNER\n' >> "$rigWs/.local/.agents/magic-team.agent.env"
printf 'SLACK_USER_TOKEN=rig-user-token-COORD\n' > "$rigWs/.local/.agents/magic-coordinator.agent.env"
printf '{"ok":true,"user":{"name":"rig","real_name":"Rig","profile":{"display_name":"Rig"}}}\n' > "$rigTmp/users-info.json"
: > "$rigTmp/calls"
[ ! -e "$rigWs/.local/agents/cache/slack-identities.cache" ] || rigRefuse "the identity cache is not empty before the fresh round"
rigRound "URIGADMIN" fresh
rigAssert "with an empty cache the owner and the admin are handed over" "$( rigTs )" "1 2 6 8"
rigRound "URIGADMIN" fresh
rigAssert "the next round hands over the same rows" "$( rigTs )" "1 2 6 8"
rigAssert "two rounds made the member's two calls once, and none for the owner's account" "$( LC_ALL=C tr '\n' '|' < "$rigTmp/calls" )" "auth.test rig-user-token-COORD|users.info rig-user-token-COORD|"

rigStatus(){ ## the status the last round returned, 0 where it left none
	[ -f "$rigTmp/out/rc" ] && tr -d '\n' < "$rigTmp/out/rc" || printf 'rc=0'
}
echo "-- 8. a team channel that does not resolve --"
rigFail=channel ; rigRound "URIGADMIN"
rigAssert "with every direct conversation unread too, the source is unread" "$( rigStatus )" "rc=2"
rigFail=channel-once ; rigRound "URIGADMIN"
rigAssert "the round after a failed resolve reads the channel under its id" "$( grep -c -x '# in CTEAMRIG.*' "$rigTmp/out/now" 2> /dev/null || : )" "1"
echo "-- 9. a person probe whose load fails --"
rigFail=load ; rigRound "URIGADMIN"
rigAssert "it says unread" "$( rigStatus )" "rc=2"

if [ "$rigFails" -ne 0 ] ; then
	printf 'HOLDING CALLS PROBE: FAILED, %d of %d assertions red\n' "$rigFails" "$(( rigPasses + rigFails ))" >&2
	exit 1
fi
printf 'HOLDING CALLS PROBE: OK (%d assertions, offline)\n' "$rigPasses"
