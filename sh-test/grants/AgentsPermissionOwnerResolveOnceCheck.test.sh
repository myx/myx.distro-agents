#!/usr/bin/env bash
## Behavioural check on how often AgentsToolsPermissionIsHumanOwner reads the owner's account from the workspace settings (sh-lib/grants/AgentsTools.PermissionHolds.decl.include).
## The account is one setting of the team scope, so a process reads it once and answers every later call from the kept value, for as long as the settings file reads the same. Held:
##   1. THE INSTRUMENT: a wrapper around the settings reader counts its calls, and a read made here is counted
##   2. FIVE CALLS, UNCHANGED SETTINGS: the reader is asked once, and each answer is the one a fresh read gives
##   3. A NAME THAT ENDS EARLY (human-owner, a member) reads nothing
##   4. A SETTING CHANGED THROUGH THE READER'S OWN WRITE, or the file edited or removed, is seen by the very next call
## Offline, in a rig workspace whose settings file is its own; the reader is the real one, wrapped.
set -u
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set}"
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigRefuse(){
	echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1
}
. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsPermissionOwnerResolveOnceCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
trap 'chmod -R u+w "$rigTmp" 2> /dev/null ; rm -rf -- "$rigTmp"' EXIT
rigWs="$rigTmp/ws"
mkdir -p "$rigWs/.local/temp" "$rigWs/.local/.agents" "$rigWs/.local/agents" || rigRefuse "the rig folders could not be made"
rigSettings="$rigWs/.local/.agents/magic-team.agent.env"
printf 'SLACK_CHANNEL_MAGIC_TEAM=CTEAM\nSLACK_CHANNEL_HUMAN_OWNER=UOWNERONE\n' > "$rigSettings"
rigPass=0
rigFail=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then
		printf '  PASS  %s\n' "$1" ; rigPass=$(( rigPass + 1 ))
	else
		printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFail=$(( rigFail + 1 ))
	fi
}
## One process in the rig: the settings reader wrapped to log each call, then the program in $1 run. Prints what the program prints.
rigProcess(){ ## program
	: > "$rigTmp/reads.log"
	env -i MDAT_WORKSPACE_MODE=team-rig HOME="$rigTmp" PATH="/usr/bin:/bin:/usr/sbin:/sbin" MMDAPP="$rigWs" MDAT_DATA_ROOT="$rigTmp/data" MDLT_ORIGIN="$MDLT_ORIGIN" \
		MDLT_OPTION="--run-from-path $MDLT_ORIGIN" MDSC_CMD=rig RIG_LOG="$rigTmp/reads.log" RIG_SETTINGS="$rigSettings" \
		bash -c '
			cd "$MMDAPP" && rigLib="$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib"
			. "$rigLib/grants/AgentsTools.PermissionHolds.decl.include" && . "$rigLib/settings/AgentsTools.ConfigOption.decl.include" || exit 3
			eval "$( declare -f AgentsToolsConfigOption | sed "1s/.*/rigOrigOption()/" )"
			AgentsToolsConfigOption(){ printf "%s\n" "$*" >> "$RIG_LOG" ; rigOrigOption "$@" ; }
			rigWho(){ ## names -- the reads so far, then the answer of each name: 1 the owner, 0 not
				local rigName rigOut=""
				for rigName in "$@" ; do AgentsToolsPermissionIsHumanOwner "$rigName" && rigOut="$rigOut 1" || rigOut="$rigOut 0" ; done
				printf "%s |%s\n" "$( wc -l < "$RIG_LOG" | tr -d " " )" "$rigOut"
			}
			'"$1"'
		' rig
}

echo "-- 1. the instrument --"
rigAssert "a read made here through the wrapper is counted" "$( rigProcess 'AgentsToolsConfigOption magic-team --select SLACK_CHANNEL_HUMAN_OWNER > /dev/null ; wc -l < "$RIG_LOG" | tr -d " "' )" "1"

echo "-- 2. five calls, unchanged settings --"
rigAssert "the settings are read once, and the answers are the owner's account yes, any other name no" \
	"$( rigProcess 'rigWho UOWNERONE someone UOWNERONE other UOWNERONE' )" "1 | 1 0 1 0 1"

echo "-- 3. a name that ends early --"
rigAssert "human-owner and a member name answer without a read" "$( rigProcess 'rigWho human-owner magic-developer keeper-x partner-y client-z ""' )" "0 | 1 0 0 0 0 0"

echo "-- 4. a changed setting is seen at once --"
rigAssert "a write through the reader's own upsert is seen by the next call" \
	"$( rigProcess 'rigWho UOWNERONE ; AgentsToolsConfigOption magic-team --upsert SLACK_CHANNEL_HUMAN_OWNER UOWNERTWO > /dev/null 2>&1 ; rigWho UOWNERONE UOWNERTWO' | tr "\n" "/" )" "1 | 1/3 | 0 1/"
rigAssert "a file edited by hand is seen by the next call" \
	"$( rigProcess 'rigWho UOWNERTWO ; printf "SLACK_CHANNEL_HUMAN_OWNER=UOWNERTHREE\n" > "$RIG_SETTINGS" ; rigWho UOWNERTWO UOWNERTHREE' | tr "\n" "/" )" "1 | 1/2 | 0 1/"
rigAssert "a file removed is seen by the next call: nobody is the owner by account" \
	"$( rigProcess 'rigWho UOWNERTHREE ; rm -f "$RIG_SETTINGS" ; rigWho UOWNERTHREE' | tr "\n" "/" )" "1 | 1/2 | 0/"

echo "-- 5. the owners role --"
printf 'HUMAN_OWNER_CONSOLE_ACCOUNT=ana\nHUMAN_OWNER_MEMBERS=magic-x user-ana magic-y\nSLACK_CHANNEL_HUMAN_OWNER=UOWNERFIVE\n' > "$rigSettings"
rigRole='. "$rigLib/questions/AgentsTools.Authority.decl.include" ; agentsAuthorityCallerKind=member ; agentsAuthorityCallerId=magic-y ; rigReads(){ wc -l < "$RIG_LOG" | tr -d " " ; }'
rigAssert "the console account is read once for four asks, and only the mapped one is the owner" \
	"$( rigProcess "$rigRole"' ; for rigName in user-ana user-ana user-ana user-bob ; do AgentsToolsAuthorityOwnerNamed $rigName && printf Y || printf N ; done ; printf " %s" "$( rigReads )"' )" "YYYN 1"
printf 'HUMAN_OWNER_MEMBERS=magic-x user-ana magic-y\n' > "$rigSettings"
rigAssert "the role's members are read once for four asks, and only a member of them holds the role" \
	"$( rigProcess "$rigRole"' ; for rigName in magic-y magic-y magic-x magic-z ; do agentsAuthorityCallerId=$rigName ; AgentsToolsAuthorityRoleHeld && printf Y || printf N ; done ; printf " %s" "$( rigReads )"' )" "YYYN 1"
printf 'HUMAN_OWNER_CONSOLE_ACCOUNT=ana\nHUMAN_OWNER_MEMBERS=magic-x user-ana magic-y\nSLACK_CHANNEL_HUMAN_OWNER=UOWNERFIVE\n' > "$rigSettings"
rigAssert "the role's members, asked after the role was held, cost no read, and the console account is no member" \
	"$( rigProcess "$rigRole"' ; AgentsToolsAuthorityRoleHeld ; rigList="$( AgentsToolsOwnerRoleMembers )" ; printf "%s" "$rigList" | tr "\n" "/" ; printf " %s" "$( rigReads )"' )" "magic-x/magic-y 1"
printf 'HUMAN_OWNER_CONSOLE_ACCOUNT=ana\nSLACK_CHANNEL_HUMAN_OWNER=UOWNERFIVE\n' > "$rigSettings"
rigAssert "with no members set, the role is the one owner account" "$( rigProcess "$rigRole"' ; AgentsToolsOwnerRoleMembers' )" "UOWNERFIVE"

if [ "$rigFail" -gt 0 ] ; then
	echo "⛔ PERMISSION OWNER RESOLVE ONCE CHECK FAILED: $rigFail of $(( rigPass + rigFail )) assertion(s)" >&2 ; exit 1
fi
echo "PERMISSION_OWNER_RESOLVE_ONCE: OK ($rigPass assertions, offline)"
