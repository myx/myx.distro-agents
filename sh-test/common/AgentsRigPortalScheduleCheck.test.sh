#!/usr/bin/env bash
## AgentsRigPortalScheduleCheck -- the schedule of the team in the Hub: what holds now, the next change, who is away and the week by hours, and a vacation or overtime set and ended by an admin. On a scratch rig, offline.
[ -z "${LC_ALL:-}" ] || { LANG="$LC_ALL" ; export LANG ; unset LC_ALL ; } ; LC_COLLATE=C ; export LC_COLLATE
set -u
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set}"
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigPackage="$MDLT_ORIGIN/myx/myx.distro-agents"
rigRefuse(){ echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1 ; }
[ -f "$rigPackage/sh-lib/rig/AgentsRigPortalTool.sh" ] || rigRefuse "the tool program is not at the origin this workspace resolves"
command -v python3 > /dev/null || rigRefuse "this machine has no python3"
. "$rigPackage/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsRigPortalScheduleCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
trap 'rm -rf -- "$rigTmp"' EXIT
rigWs="$rigTmp/ws" ; rigSkills="$rigWs/.local/agents/members"
mkdir -p "$rigTmp/data/board" "$rigTmp/home/.agents/magic-team" "$rigWs/.local/.agents" "$rigSkills/magic-coordinator" "$rigSkills/keeper-x/reference" || exit 1
for rigName in magic-coordinator keeper-x ; do
	printf -- '---\nname: %s\nstatus: active\ninvocation_mode: auto\ndescription: Looks after the "farm" and its halls.\n---\n\n# %s\n' "$rigName" "$rigName" > "$rigSkills/$rigName/SKILL.md"
	printf -- '---\nmaintainers: rig\n---\n\n- **Domain**: the farm,\n  and the hall beside it\n- **Reports to**: the coordinator\n' > "$rigSkills/$rigName/$rigName.basic.md"
	printf '# rig armed\n' > "$rigSkills/$rigName/$rigName.armed.md"
	printf '%s\t%s\tsource-symlink\tmyx/pkg/skillset/%s\t%s\n' "$rigName" "$rigWs" "$rigName" "$rigSkills/$rigName" >> "$rigTmp/home/.agents/magic-team/members.registry"
done
printf 'ws\t%s\n' "$rigWs" > "$rigTmp/home/.agents/magic-team/directories.registry"
cd "$rigWs" || exit 1

## the notice of a planned maintenance goes to a file in place of the event track
printf 'DistroAgentsTools(){ { printf "%%s " "$@" ; cat ; } >> "%s" ; }\n' "$rigTmp/notices" > "$rigTmp/bash.env"

rigFails=0 rigPasses=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then
		printf '  PASS  %s\n' "$1" ; rigPasses=$(( rigPasses + 1 ))
	else
		printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFails=$(( rigFails + 1 ))
	fi
}
rigAsk(){ ## command, its arguments as JSON
	rigStatus=0
	rigAnswer="$( printf '{"person": {"account": "ada", "tier": "tier-admin"}, "role": "", "arguments": %s}\n' "$2" \
		| env -i BASH_ENV="$rigTmp/bash.env" TZ=UTC MDAT_SCHEDULE_THREAD=off MDAT_COMMS_READER=off MDAT_WORKSPACE_MODE=team-rig HOME="$rigTmp/home" PATH="$PATH" MMDAPP="$rigWs" MDLT_ORIGIN="$MDLT_ORIGIN" MDLT_OPTION="--run-from-path $MDLT_ORIGIN" \
			MDAT_DATA_ROOT="$rigTmp/data" bash "$rigPackage/sh-lib/rig/AgentsRigPortalTool.sh" "$1" 2> "$rigTmp/err" )" || rigStatus=$?
}
rigPick(){ ## a Python expression over `frameData`, the answer as it was parsed
	printf '%s' "$rigAnswer" | python3 -c 'import json, sys; frameData = json.load(sys.stdin); recordData = frameData["arguments"]; print(eval(sys.argv[1]))' "$1" 2>&1 | tail -n 1
}

rigFlag(){ ## name -- whether it holds, and whether its end is known
	rigPick "[(flagData['holds'], flagData['left'] > 0) for flagData in recordData['flags'] if flagData['name'] == '$1']"
}
rigBy(){ rigPick "[flagData['by'] for flagData in recordData['flags'] + recordData['away'] if flagData['by']]" ; } ## who set what holds
rigAway(){ rigPick "[(awayData['member'], awayData['flag'], awayData['left'] > 0) for awayData in recordData['away']]" ; }
rigUntil(){ echo "$(( $( date +%s ) + $1 ))" ; } ## seconds from now

rigAsk schedule-read '{}'
rigAssert "the schedule answers with now, the next change, its flags, who is away and the week" "$rigStatus $( rigPick '[frameData["command"], sorted(recordData)]' )" "0 ['schedule-record', ['away', 'day', 'flags', 'next', 'plan', 'time', 'week', 'zone']]"
rigAssert "the week has seven days of twenty-four hours, from monday" "$( rigPick '[[dayData["day"] for dayData in recordData["week"]], {len(dayData["hours"]) for dayData in recordData["week"]}]' )" "[['mon', 'tue', 'wed', 'thu', 'fri', 'sat', 'sun'], {24}]"
rigAssert "nobody is away, and nothing is said of a flag that belongs to one member" "$( rigAway ) $( rigFlag vacation ) $( rigFlag overtime )" "[] [] [(False, False)]"

rigAsk schedule-flag "{\"flag\": \"vacation\", \"member\": \"keeper-x\", \"act\": \"set\", \"until\": $( rigUntil 7200 )}"
rigAssert "a vacation is set for one member" "$rigStatus $rigAnswer" '0 {"command":"schedule-set","arguments":{}}'
rigAsk schedule-read '{}' ; rigAssert "and it is away until then, and the schedule says who set it" "$( rigAway ) $( rigBy )" "[('keeper-x', 'vacation', True)] ['ada']"
rigAsk schedule-flag '{"flag": "vacation", "member": "keeper-x", "act": "set", "until": 0}'
rigAsk schedule-read '{}' ; rigAssert "with no end it is away until it is ended" "$( rigAway )" "[('keeper-x', 'vacation', False)]"
rigAsk schedule-flag '{"flag": "vacation", "member": "keeper-x", "act": "end", "until": 0}'
rigAsk schedule-read '{}' ; rigAssert "and is back when it is ended, with nothing kept of who set it" "$rigStatus $( rigAway ) $( grep -r -c -h 'SET_BY' "$rigWs/.local/.agents" | sort -u )" "0 [] 0"
rigAsk schedule-flag "{\"flag\": \"overtime\", \"member\": \"\", \"act\": \"set\", \"until\": $( rigUntil 7200 )}"
rigAssert "overtime is set for the team" "$rigStatus" "0"
rigAsk schedule-read '{}' ; rigAssert "and holds" "$( rigFlag overtime | cut -c1-6 )" "[(True"
rigAsk schedule-flag '{"flag": "overtime", "member": "", "act": "end", "until": 0}'
rigAsk schedule-read '{}' ; rigAssert "and is ended" "$( rigFlag overtime )" "[(False, False)]"

rigMaintenance="$( rigUntil 3600 )"
rigAsk schedule-flag "{\"flag\": \"planned-maintenance\", \"member\": \"\", \"act\": \"set\", \"until\": $rigMaintenance}"
rigAssert "a planned maintenance is set" "$rigStatus $rigAnswer" '0 {"command":"schedule-set","arguments":{}}'
rigAsk schedule-read '{}' ; rigAssert "and holds until its end" "$( rigFlag planned-maintenance ) $( rigBy )" "[(True, True)] ['ada']"
rigAssert "the event track is told who set it" "$( grep -c -- '--kind maintenance .*planned-maintenance set until [0-9]* by ada in the Hub:' "$rigTmp/notices" )" "1"
rigAsk schedule-flag '{"flag": "planned-maintenance", "member": "", "act": "end", "until": 0}'
rigAsk schedule-read '{}' ; rigAssert "and is ended, which is told too" "$( rigFlag planned-maintenance ) $( grep -c 'planned-maintenance cleared by ada in the Hub$' "$rigTmp/notices" )" "[(False, False)] 1"

rigTimes(){ rigAsk schedule-times "{\"start\": \"$1\", \"until\": \"$2\", \"days\": \"$3\", \"weekend\": \"$4\"}" ; } ## from, until, days, weekend
rigPlan(){ rigAsk schedule-read '{}' ; rigPick "[recordData['plan'][planField] for planField in ('start', 'until', 'days', 'weekend')]" ; }
rigTimes 08:30 17:00 mon,tue sat,sun
rigAssert "the work time and the weekend are set" "$rigStatus $rigAnswer" '0 {"command":"schedule-set","arguments":{}}'
rigAssert "and are read back, each day by its name" "$( rigPlan )" "['08:30', '17:00', ['mon', 'tue'], ['sat', 'sun']]"
rigTimes 09:00 18:00 workdays fri,sat
rigAssert "the work days follow the weekend where they are set so" "$( rigPlan )" "['09:00', '18:00', ['mon', 'tue', 'wed', 'thu', 'sun'], ['fri', 'sat']]"
rigTimes 10:00 11:00 mon "sat,--no"
rigAssert "a weekend that is no list of days is refused, and the work time stays as it was" "$rigStatus $( tail -n 1 "$rigTmp/err" ) $( rigPlan )" "1 the weekend is no list of days ['09:00', '18:00', ['mon', 'tue', 'wed', 'thu', 'sun'], ['fri', 'sat']]"
rigTimes 18:00 09:00 mon sat,sun
rigAssert "a start after its end is refused, and nothing is stored" "$rigStatus $( grep -c 'the start before the until' "$rigTmp/err" ) $( rigPlan )" "1 1 ['09:00', '18:00', ['mon', 'tue', 'wed', 'thu', 'sun'], ['fri', 'sat']]"
rigTimes 09:00 18:00 daily fri,sat
rigAssert "work on every day is seven days" "$( rigPlan )" "['09:00', '18:00', ['mon', 'tue', 'wed', 'thu', 'fri', 'sat', 'sun'], ['fri', 'sat']]"

rigRefused(){ ## what is asserted, the arguments, the words
	rigAsk schedule-flag "$2" ; rigAssert "$1" "$rigStatus $( tail -n 1 "$rigTmp/err" )" "1 $3"
}
rigRefused "a vacation is of somebody" '{"flag": "vacation", "member": "", "act": "set", "until": 0}' "no such member"
rigRefused "a member nobody has is refused" '{"flag": "vacation", "member": "nobody-here", "act": "set", "until": 0}' "no such member"
rigRefused "and so is an option" '{"flag": "vacation", "member": "--no", "act": "set", "until": 0}' "no such member"
rigRefused "a flag that is not of an admin is refused" '{"flag": "emergency", "member": "", "act": "set", "until": 0}' "no such flag"
rigRefused "a maintenance with no end is refused" '{"flag": "planned-maintenance", "member": "", "act": "set", "until": 0}' "a planned maintenance needs an end"
rigRefused "a maintenance is of no member" '{"flag": "planned-maintenance", "member": "keeper-x", "act": "set", "until": 0}' "no such member"
rigRefused "an act nobody knows is refused" '{"flag": "overtime", "member": "", "act": "turn", "until": 0}' "no such act"
rigRefused "an end that has passed is refused" '{"flag": "overtime", "member": "", "act": "set", "until": 1000}' "the end has passed"
rigRefused "an end that is no moment is refused" '{"flag": "overtime", "member": "", "act": "set", "until": "2 days"}' "the end is no moment"

echo "AgentsRigPortalScheduleCheck: $rigPasses passed, $rigFails failed"
[ "$rigFails" = 0 ]
