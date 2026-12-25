#!/usr/bin/env bash
# ^^^ for syntax checking in the editor only
##
## The helpers of the checks that hold how long a work-duty lives and what calls one (AgentsDutyLifetimeCheck, AgentsDutyCallsCheck): the milestones
## and the cache log a duty's stand-in run keeps, and the count of the schedule's "told to go" lines.
## Sourced by the check, after rig-schedule-loop.include.sh and rigScheduleSetup:
##   . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/rig-schedule-duty.include.sh"
##
##   rigIso <epoch>  rigNo <member>  rigIdle <member> <seconds idle>  rigCache <member> read|wrote|nothing|none  rigTold <run name> <member>
##

rigIso(){ ## epoch -- the stamp of a milestone
	date -u -r "$1" +%Y-%m-%dT%H:%M:%SZ 2> /dev/null || date -u -d "@$1" +%Y-%m-%dT%H:%M:%SZ
}
rigNo(){ ## member -- its number, 02 to 10
	printf '%s' "${1##*-}"
}
rigIdle(){ ## member, seconds idle at the clock of the rig -- the milestones of its run: it began, then waited, and a quiet round came back and waited again
	local idleNow idleSpawn
	idleNow="$( cat "$rigDir/now.epoch" )"
	eval "idleSpawn=\"\$rigSpawnOf$( rigNo "$1" )\""
	printf '%s start\n%s wait going idle\n%s wait going idle\n' "$( rigIso $(( idleNow - $2 - 300 )) )" "$( rigIso $(( idleNow - $2 )) )" "$( rigIso $(( idleNow - $2 + 200 )) )" > "$rigStores/$idleSpawn/milestones"
}
rigCache(){ ## member, read|wrote|nothing|none -- the log of its run: an older line of the other kind first, then the last round-1 line (none: a log with no such line)
	local cacheSpawn cacheRecord cacheLog
	eval "cacheSpawn=\"\$rigSpawnOf$( rigNo "$1" )\""
	cacheRecord="$rigSp/$cacheSpawn/$cacheSpawn.spawn.md" ; cacheLog="$rigStores/$cacheSpawn/rig-output.log"
	case "$2" in
		read) printf '%s\n' '   shared prefix -- round 1 cached nothing: the prefix is under the model minimum' '   some work' '   shared prefix -- round 1 read 4100 tokens from the cache' '   more work' > "$cacheLog" ;;
		wrote) printf '%s\n' '   shared prefix -- round 1 read 4100 tokens from the cache' '   some work' '   shared prefix -- round 1 wrote 4100 tokens to the cache for the next session' '   more work' > "$cacheLog" ;;
		nothing) printf '%s\n' '   shared prefix -- round 1 read 4100 tokens from the cache' '   some work' '   shared prefix -- round 1 cached nothing: the prefix is under the model minimum, or its markers were not honoured' '   more work' > "$cacheLog" ;;
		none) printf '%s\n' '   some work' '   more work' > "$cacheLog" ;;
	esac
	LC_ALL=C grep -v '^output-file: ' "$cacheRecord" | awk -v outLogPath="$cacheLog" '{ print ; } /^status: / { print "output-file: " outLogPath ; }' > "$cacheRecord.next" && mv -f "$cacheRecord.next" "$cacheRecord"
}
rigTold(){ ## run name, member -- how many lines of that iteration say the member's duty is told to go
	local toldSpawn
	eval "toldSpawn=\"\$rigSpawnOf$( rigNo "$2" )\""
	rigSaid "$1" "work-duty: $toldSpawn of $2 is told to go"
}
