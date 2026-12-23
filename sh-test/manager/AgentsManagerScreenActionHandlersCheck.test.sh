#!/usr/bin/env bash
# ^^^ for syntax checking in the editor only
##
## Behavioural check on the console screen's action commands (S7 item 16): every command whose
## "does" is an action names an entry in ACTION_HANDLERS. Offline: loads the screen and its parts.
##
set -u
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigPackage="$MDLT_ORIGIN/myx/myx.distro-agents"
rigDriver="$rigPackage/sh-test/check-fixtures/manager-screen.driver.py"
rigProbe="$rigPackage/sh-test/check-fixtures/manager-screen.actions-probe.py"
rigScreen="$MDLT_ORIGIN/myx/myx.distro-.local/sh-lib/manager/LocalManagerScreen.py"
rigPython="$( command -v python3 )" || { echo "⛔ ERROR: no python3 on PATH" >&2 ; exit 1 ; }
[ -f "$rigDriver" ] || { echo "⛔ ERROR: the screen driver is missing: $rigDriver" >&2 ; exit 1 ; }
[ -f "$rigProbe" ] || { echo "⛔ ERROR: the action probe is missing: $rigProbe" >&2 ; exit 1 ; }
[ -f "$rigScreen" ] || { echo "⛔ ERROR: the screen is missing: $rigScreen" >&2 ; exit 1 ; }

rigPass=0
rigFail=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then
		printf '  PASS  %s\n' "$1" ; rigPass=$(( rigPass + 1 ))
	else
		printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFail=$(( rigFail + 1 ))
	fi
}

rigReport="$( "$rigPython" -B "$rigProbe" "$rigDriver" "$rigScreen" )" || { echo "⛔ ERROR: the action probe failed" >&2 ; exit 1 ; }
rigActions="$( printf '%s\n' "$rigReport" | sed -n 's/^actionCount=//p' )"
rigMissing="$( printf '%s\n' "$rigReport" | sed -n 's/^missingHandlers=//p' )"
rigControl="$( printf '%s\n' "$rigReport" | sed -n 's/^controlHandlers=//p' )"

rigAssert "the screen's commands declare actions to audit" "$( [ "${rigActions:-0}" -gt 0 ] && printf yes || printf no )" "yes"
rigAssert "every action command has an ACTION_HANDLERS entry" "$rigMissing" ""
rigAssert "the audit catches a planted action with no handler" "$rigControl" "no-such-action"

if [ "$rigFail" -ne 0 ] ; then
	echo "⛔ MANAGER SCREEN ACTION HANDLERS CHECK FAILED: $rigFail of $(( rigPass + rigFail )) assertion(s)" >&2
	exit 1
fi
printf 'MANAGER_SCREEN_ACTION_HANDLERS: OK (%d assertions, offline)\n' "$rigPass"
