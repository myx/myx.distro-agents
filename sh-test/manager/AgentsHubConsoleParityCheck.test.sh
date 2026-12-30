#!/usr/bin/env bash
## AgentsHubConsoleParityCheck -- whatever the manager console can read, open or do, the Hub does too, or the list of pairs says that it is missing or why it stays in a terminal.
## The console’s side comes from the registries its plugins build, for its five apps joined (manager-registry.py), so a new plugin fails here until it is named. The number of what is missing may only go down.
## It holds that the Hub has the command or the list that a pair names. It does not compare what the two answer. Offline: it reads the tree, and writes only the kept parts of the screen, in its own folder.
[ -z "${LC_ALL:-}" ] || { LANG="$LC_ALL" ; export LANG ; unset LC_ALL ; } ; LC_COLLATE=C ; export LC_COLLATE
set -u
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set}"
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigPackage="$MDLT_ORIGIN/myx/myx.distro-agents"
rigRefuse(){ echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1 ; }
command -v python3 > /dev/null || rigRefuse "this machine has no python3"
. "$rigPackage/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsHubConsoleParityCheck )" || exit 1
trap 'rm -rf -- "$rigTmp"' EXIT
rigFails=0 rigPasses=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then
		printf '  PASS  %s\n' "$1" ; rigPasses=$(( rigPasses + 1 ))
	else
		printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFails=$(( rigFails + 1 ))
	fi
}
rigCompare(){ ## pairs, units, the lists of the Hub, its commands
	awk -F '\t' -f "$rigPackage/sh-test/check-fixtures/hub-console-parity.awk" hubLists="$3" hubCommands="$4" "$1" "$2"
}

## A made-up Hub and console first: each fault is told, and a whole list has none.
printf 'home\ttier-contact\trole\t-\n' > "$rigTmp/lists"
printf 'stop\ttool\ttier-admin\trig\town\t-\ngo\tlater\ttier-admin\trig\town\t-\n' > "$rigTmp/commands"
printf 'read\t--a\tagents\nact\t--b\tlocal\ncommand\tc\tlocal\nlevel\td\tlocal\n' > "$rigTmp/units"
rigFaults(){ ## the pairs
	printf '%b' "$1" > "$rigTmp/pairs"
	rigCompare "$rigTmp/pairs" "$rigTmp/units" "$rigTmp/lists" "$rigTmp/commands" | awk -F '\t' '$1 == "FAULT" { faultText = faultText ( faultText != "" ? "; " : "" ) $2 ; } $1 == "COUNT" { faultText = faultText " [" $2 " " $3 " " $4 " " $5 "]" ; } END { print faultText ; }'
}
rigWhole='read\t--a\thub\thome\nact\t--b\thub\tstop\ncommand\tc\tterminal\tkeys\nlevel\td\tmissing\n'
rigAssert "a whole list has no fault, and each state is counted" "$( rigFaults "limit\tmissing\t1\n$rigWhole" )" " [4 2 1 1]"
rigAssert "more missing than the limit is a fault" "$( rigFaults "limit\tmissing\t0\n$rigWhole" )" "more is missing than before: 1 over 0 [4 2 1 1]"
rigAssert "less missing than the limit asks for the lower limit" "$( rigFaults "limit\tmissing\t2\n$rigWhole" )" "less is missing, so the limit goes down to 1 [4 2 1 1]"
rigAssert "what the console has and no pair names is a fault" "$( rigFaults "limit\tmissing\t0\n${rigWhole%level*}" )" "not named: level d (local) [4 2 0 1]"
rigAssert "a pair the console has no more is a fault" "$( rigFaults "limit\tmissing\t1\n${rigWhole}level\te\thub\thome\n" )" "the console has it no more: level e [4 2 1 1]"
rigAssert "a command that the Hub does not serve yet, and a name it has not, are faults" "$( rigFaults "limit\tmissing\t1\n${rigWhole/stop/go nope}" )" "the Hub does not do go: act --b; the Hub does not do nope: act --b [4 2 1 1]"
rigAssert "a terminal pair with no reason is a fault" "$( rigFaults "limit\tmissing\t1\n${rigWhole/keys/}" )" "no reason: command c [4 2 1 1]"
rigAssert "a Hub pair with no name is a fault" "$( rigFaults "limit\tmissing\t1\n${rigWhole/stop/}" )" "no name of the Hub: act --b [4 2 1 1]"
rigAssert "a pair named twice, and a state there is not, are faults" "$( rigFaults "limit\tmissing\t1\nlevel\td\tsoon\tx\n$rigWhole" )" "no such state: level d soon; named twice: level d [4 2 1 1]"
: > "$rigTmp/units"
rigAssert "a console that names nothing is a fault" "$( rigFaults "limit\tmissing\t0\n" )" "the console named nothing [0 0 0 0]"

## The real two.
PYTHONDONTWRITEBYTECODE=1 XDG_CACHE_HOME="$rigTmp" python3 -B "$rigPackage/sh-test/check-fixtures/manager-registry.py" "$MDLT_ORIGIN/myx/myx.distro-.local/sh-lib/manager/LocalManagerScreen.py" > "$rigTmp/units" || rigRefuse "the console did not name what it has"
rigCompare "$rigPackage/sh-test/check-fixtures/hub-console-parity.list" "$rigTmp/units" "$rigPackage/sh-lib/rig/rig-portal-lists.list" "$rigPackage/sh-lib/rig/rig-portal-commands.list" > "$rigTmp/result" || rigRefuse "the two could not be compared"
rigAssert "the console and the Hub are paired whole" "$( grep '^FAULT' "$rigTmp/result" )" ""
awk -F '\t' '$1 == "MISSING" || $1 == "TERMINAL" { print "  " tolower($1) "  " $2 ; } $1 == "COUNT" { print "  The console has " $2 ": the Hub does " $3 ", " $4 " are missing, " $5 " stay in a terminal." ; }' "$rigTmp/result"
[ "$rigFails" = 0 ] || { echo "HUB_CONSOLE_PARITY: FAILED ($rigFails of $(( rigFails + rigPasses )))" ; exit 1 ; }
echo "HUB_CONSOLE_PARITY: OK ($rigPasses checks, offline)"
