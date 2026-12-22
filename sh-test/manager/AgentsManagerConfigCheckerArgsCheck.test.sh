#!/usr/bin/env bash
# ^^^ for syntax checking in the editor only
##
## Behavioural check on the Config Checker read floor (S7 audit, sketch 14.8): the screen's checker
## read runs `--manager-check-run` without `--local`, so its sign-in and token-connectivity checks
## are not skipped. The separate live check covers the actual installation.
## Offline: reads the screen's read specification only; no operation is called.
set -u
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigConfig="$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/manager/AgentsManagerScreen.Configuration.py"
[ -f "$rigConfig" ] || { echo "⛔ ERROR: the Configuration part is missing: $rigConfig" >&2 ; exit 1 ; }
rigLine="$( LC_ALL=C grep -n '"list:configuration/checker"' "$rigConfig" | sed -n 1p | cut -d: -f1 )"
[ -n "$rigLine" ] || { echo "⛔ ERROR: the checker read declaration is missing" >&2 ; exit 1 ; }
rigSpec="$( sed -n "${rigLine},$(( rigLine + 2 ))p" "$rigConfig" )"

rigPass=0
rigFail=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then
		printf '  PASS  %s\n' "$1" ; rigPass=$(( rigPass + 1 ))
	else
		printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFail=$(( rigFail + 1 ))
	fi
}
rigAssert "the checker read calls --manager-check-run" "$( printf '%s\n' "$rigSpec" | grep -c -F -- '--manager-check-run' || : )" "1"
rigAssert "the checker read does not pass --local, so sign-in and token connectivity are not skipped" "$( printf '%s\n' "$rigSpec" | grep -c -F -- '--local' || : )" "0"

if [ "$rigFail" -ne 0 ] ; then
	echo "⛔ CONFIG CHECKER ARGS CHECK FAILED: $rigFail of $(( rigPass + rigFail )) assertion(s)" >&2
	exit 1
fi
printf 'CONFIG_CHECKER_ARGS: OK (%d assertions, offline)\n' "$rigPass"
