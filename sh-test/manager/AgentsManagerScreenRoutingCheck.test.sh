#!/usr/bin/env bash
## Behavioural check on the root Routing of the deploy console: the routers, what an apply would change on one, and the apply after its typed name.
## The rows are the stand-in's; the operations have a check of their own (AgentsManagerDeployRouteCheck). Offline.
set -u
: "${MDAT_WORKSPACE_MODE:=team-rig}" ; export MDAT_WORKSPACE_MODE
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigScreen="$MDLT_ORIGIN/myx/myx.distro-.local/sh-lib/manager/LocalManagerScreen.py"
rigFixtures="$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures"
rigRefuse(){ echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1 ; }
[ -f "$rigScreen" ] || rigRefuse "the screen is not at the origin: $rigScreen"
[ -f "$rigFixtures/manager-screen.driver.py" ] || rigRefuse "the driver of the screen tests is missing"
rigPython="$( command -v python3 )" || rigRefuse "no python3 on PATH"
. "$rigFixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsManagerScreenRoutingCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
trap 'rm -rf -- "$rigTmp"' EXIT
export TZ=UTC

rigPassCount=0
rigFailCount=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then
		printf '  PASS  %s\n' "$1" ; rigPassCount=$(( rigPassCount + 1 ))
	else
		printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFailCount=$(( rigFailCount + 1 ))
	fi
}
rigCase(){ ## name -- a fresh rig with two routers: one applied before, and one never
	export MANAGER_SCREEN_RIG="$rigTmp/$1"
	mkdir -p "$MANAGER_SCREEN_RIG"
	: > "$MANAGER_SCREEN_RIG/calls"
	echo rows > "$MANAGER_SCREEN_RIG/mode"
	: > "$MANAGER_SCREEN_RIG/rows"
	printf 'route-router\trouter-one\tone.example:27\trepo/net/net.json\t1791000000\t1\t0\t1\nroute-router\trouter-two\ttwo.example:27\trepo/net/net.json\tnone\t0\t0\t0\n' > "$MANAGER_SCREEN_RIG/rows.--manager-deploy-route-read"
	printf 'route-router\trouter-one\tone.example:27\trepo/net/net.json\t1791000000\t1\t0\t1\nroute-plan\t00aa11bb22cc33dd\nroute-change\tremoved\ttargets\told.example\t\nroute-change\tadded\tservers\tgamma\t\nroute-entry\tservers\tgamma\n' > "$MANAGER_SCREEN_RIG/rows.--manager-deploy-route-read router-one"
	printf 'route-router\trouter-two\ttwo.example:27\trepo/net/net.json\tnone\t0\t0\t0\nroute-plan\t44aa11bb22cc33dd\nroute-entry\tservers\tgamma\n' > "$MANAGER_SCREEN_RIG/rows.--manager-deploy-route-read router-two"
	printf 'route-task\taction-9\n' > "$MANAGER_SCREEN_RIG/rows.--manager-deploy-route-apply"
}
rigScript(){ ## the commands of the driver on standard input; rigOut holds what it printed
	rigOut="$( { printf 'tools bash %s\ntable list:pending none\nwall 2026-10-13 02:30 +0000\nsize 140 50\n' "$rigFixtures/manager-screen.tools.stub.sh" ; cat ; } | "$rigPython" -I -B "$rigFixtures/manager-screen.driver.py" "$rigScreen" script --app deploy 2>&1 )" || rigOut="$rigOut"$'\n'"DRIVER-FAILED rc=$?"
}
rigVal(){ printf '%s\n' "$rigOut" | LC_ALL=C sed -n "s/^$1=//p" | sed -n 1p ; }
rigHolds(){ ## words -- whether the screen shows them
	printf '%s\n' "$rigOut" | grep -q -F -- "$1" && echo shown || echo absent
}

echo "-- 1. the routers and what waits for each --"
rigCase list
rigScript <<'RIGSCRIPT'
at @deploy-routing
wait list 30
rowids ids
show screen
RIGSCRIPT
rigAssert "one row a router" "$( rigVal ids )" ".. router-one router-two"
rigAssert "the table counts the changes, and says where they are not known" "$( rigHolds '1 added, 1 removed' ) $( rigHolds 'not known' ) $( rigHolds '2 routers.' )" "shown shown shown"
rigAssert "the driver reports no failure" "$( printf '%s\n' "$rigOut" | grep -c 'DRIVER-FAILED\|Traceback\|PluginError' )" 0

echo "-- 2. one router --"
rigCase one
rigScript <<'RIGSCRIPT'
at @deploy-routing
wait list 30
select router-one
wait view 30
turn
show screen
RIGSCRIPT
rigAssert "it names what an apply changes, and warns of what goes" "$( rigHolds 'What an apply changes' ) $( rigHolds 'old.example' ) $( rigHolds 'What is removed goes off the router with the next apply.' )" "shown shown shown"
rigCase never
rigScript <<'RIGSCRIPT'
at @deploy-routing
wait list 30
select router-two
wait view 30
turn
show screen
RIGSCRIPT
rigAssert "with no apply from here it says that nothing can be compared" "$( rigHolds 'Nothing was applied from here, so there is nothing to compare.' )" shown

echo "-- 3. the apply --"
rigCase apply
rigScript <<'RIGSCRIPT'
at @deploy-routing
wait list 30
select router-one
wait view 30
turn
keys p
turn
get ASKED
box ASKED
keys r o u t e r - t w o ENTER
turn
box SHORT
keys BACKSPACE BACKSPACE BACKSPACE o n e ENTER
turn
wait action 30
turn
get SAID
RIGSCRIPT
rigAssert "the box names what goes off the router" "$( rigVal ASKED.dialogTitle ) $( rigHolds 'goes off the router: targets old.example' )" "Apply the routing shown"
rigAssert "the name of another router applies nothing, and says so" "$( rigHolds 'nothing is applied: the name typed is not' )" shown
rigAssert "the typed name applies the plan that was shown, once" "$( grep -- '--manager-deploy-route-apply' "$MANAGER_SCREEN_RIG/calls" )" "--manager-deploy-route-apply router-one router-one 00aa11bb22cc33dd"
rigAssert "the answer names the task" "$( rigVal SAID.notice )" "the apply is asked: Tasks and Lines, line deploy, task action-9"

if [ "$rigFailCount" -ne 0 ] ; then
	echo "⛔ MANAGER SCREEN ROUTING CHECK FAILED: $rigFailCount of $(( rigPassCount + rigFailCount ))" >&2
	exit 1
fi
printf 'MANAGER_SCREEN_ROUTING: OK (%d assertions, offline)\n' "$rigPassCount"
