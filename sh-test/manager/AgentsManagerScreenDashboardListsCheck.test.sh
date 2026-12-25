#!/usr/bin/env bash
# ^^^ for syntax checking in the editor only
##
## Behavioural check on the dashboard registration floor (S7 audit, sketch 14.4): one subsystem
## registers two dashboard groups, and `.local`, source and deploy each list The Machine and
## Disk Space at their root; remote lists none.
## Offline: reads the four registration lists only; no operation is called.
set -u
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigAgents="$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/config/dashboard-panels.list"
rigLocal="$MDLT_ORIGIN/myx/myx.distro-.local/sh-lib/config/dashboard-panels.list"
rigSource="$MDLT_ORIGIN/myx/myx.distro-source/sh-lib/config/dashboard-panels.list"
rigDeploy="$MDLT_ORIGIN/myx/myx.distro-deploy/sh-lib/config/dashboard-panels.list"
rigRemote="$MDLT_ORIGIN/myx/myx.distro-remote/sh-lib/config/dashboard-panels.list"
for rigList in "$rigAgents" "$rigLocal" "$rigSource" "$rigDeploy" "$rigRemote" ; do
	[ -f "$rigList" ] || { echo "⛔ ERROR: the dashboard panel list is missing: $rigList" >&2 ; exit 1 ; }
done

rigPass=0
rigFail=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then
		printf '  PASS  %s\n' "$1" ; rigPass=$(( rigPass + 1 ))
	else
		printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFail=$(( rigFail + 1 ))
	fi
}
rigHasRootPanel(){ ## list, name -- the lines for a root panel of that name
	LC_ALL=C awk -F'\t' -v panelName="$2" '$1 == "panel" && $2 == "root" && $3 == panelName { print ; }' "$1"
}
rigAssert "the agents subsystem registers a second dashboard group, tokens" "$( LC_ALL=C awk -F'\t' '$1 == "group" && $2 == "tokens" { print $2 ; }' "$rigAgents" | sed -n 1p )" "tokens"
rigAssert "the tokens group has panels of its own" "$( LC_ALL=C awk -F'\t' '$1 == "panel" && $2 == "tokens" { panelCount++ ; } END { print panelCount + 0 ; }' "$rigAgents" )" "2"
for rigPair in ".local:$rigLocal" "source:$rigSource" "deploy:$rigDeploy" ; do
	rigWho="${rigPair%%:*}" ; rigList="${rigPair#*:}"
	rigAssert "$rigWho lists The Machine at the root" "$( rigHasRootPanel "$rigList" machine | sed -n 1p | cut -f1-3 )" "panel	root	machine"
	rigAssert "$rigWho lists Disk Space at the root" "$( rigHasRootPanel "$rigList" disk | sed -n 1p | cut -f1-3 )" "panel	root	disk"
done
rigAssert "remote lists no dashboard panel" "$( LC_ALL=C awk -F'\t' '$1 == "panel" { panelCount++ ; } END { print panelCount + 0 ; }' "$rigRemote" )" "0"

if [ "$rigFail" -ne 0 ] ; then
	echo "⛔ MANAGER SCREEN DASHBOARD LISTS CHECK FAILED: $rigFail of $(( rigPass + rigFail )) assertion(s)" >&2
	exit 1
fi
printf 'MANAGER_SCREEN_DASHBOARD_LISTS: OK (%d assertions, offline)\n' "$rigPass"
