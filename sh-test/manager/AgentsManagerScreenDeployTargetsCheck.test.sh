#!/usr/bin/env bash
## Behavioural check on the Hosts root of the deploy console: the screen of the deploy app carries
## the root, reads --manager-deploy-target-list for it, and shows one row a host from what that operation
## printed. The rows here are the stand-in's; the manager operation itself is exercised by its own check.
## Offline: the screen driver and its stand-in dispatcher.
set -u
: "${MDAT_WORKSPACE_MODE:=team-rig}" ; export MDAT_WORKSPACE_MODE
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigScreen="$MDLT_ORIGIN/myx/myx.distro-.local/sh-lib/manager/LocalManagerScreen.py"
rigFixtures="$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures"
rigDriver="$rigFixtures/manager-screen.driver.py"
rigTools="$rigFixtures/manager-screen.tools.stub.sh"
rigRefuse(){ echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1 ; }
[ -f "$rigScreen" ] || rigRefuse "the screen is not at the origin: $rigScreen"
[ -f "$rigDriver" ] || rigRefuse "the driver of the screen tests is missing"
[ -f "$rigTools" ] || rigRefuse "the stand-in for the dispatcher is missing"
rigPython="$( command -v python3 )" || rigRefuse "no python3 on PATH"
. "$rigFixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsManagerScreenDeployTargetsCheck )" || exit 1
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
rigCase(){ ## name -- a fresh rig, its stand-in rows for the deploy target list
	export MANAGER_SCREEN_RIG="$rigTmp/$1"
	mkdir -p "$MANAGER_SCREEN_RIG"
	: > "$MANAGER_SCREEN_RIG/calls"
	echo rows > "$MANAGER_SCREEN_RIG/mode"
	: > "$MANAGER_SCREEN_RIG/rows"
	printf 'deploy-target\trigrepo/aa-app\trig.example:2222\t--ssh-name rig.example --ssh-host 1.2.3.4 --ssh-port 2222\n' > "$MANAGER_SCREEN_RIG/rows.--manager-deploy-target-list"
	printf 'deploy-target\trigrepo/bb-app\tother.example:22\t--ssh-name other.example --ssh-host 2.3.4.5 --ssh-port 22\n' >> "$MANAGER_SCREEN_RIG/rows.--manager-deploy-target-list"
}
rigScript(){ ## the app, then the commands of the driver on standard input; rigOut holds what it printed
	rigOut="$( { printf 'tools bash %s\ntable list:pending none\nwall 2026-10-13 02:30 +0000\nsize 120 40\n' "$rigTools" ; cat ; } | "$rigPython" -I -B "$rigDriver" "$rigScreen" script --app "$1" 2>&1 )" || rigOut="$rigOut"$'\n'"DRIVER-FAILED rc=$?"
}
rigVal(){ printf '%s\n' "$rigOut" | LC_ALL=C sed -n "s/^$1=//p" | sed -n 1p ; }

echo "-- 1. the deploy app has Hosts, not a duplicate Deploy Targets root --"
rigCase root
rigScript deploy <<'RIGSCRIPT'
rowids ids
RIGSCRIPT
rigAssert "the deploy app does not list Deploy Targets among its roots" "$( rigVal ids | LC_ALL=C tr ' ' '\n' | LC_ALL=C grep -c -x targets )" 0
rigAssert "the deploy app lists Hosts among its roots" "$( rigVal ids | LC_ALL=C tr ' ' '\n' | LC_ALL=C grep -c -x hosts )" 1
rigAssert "the deploy app lists Deploy Projects among its roots" "$( rigVal ids | LC_ALL=C tr ' ' '\n' | LC_ALL=C grep -c -x projects )" 1
rigAssert "the driver reports no failure" "$( printf '%s\n' "$rigOut" | grep -c 'DRIVER-FAILED\|Traceback\|PluginError' )" 0

echo "-- 2. Hosts reads --manager-deploy-target-list and shows its hosts --"
rigCase shows
rigScript deploy <<'RIGSCRIPT'
at @deploy-hosts
wait list 30
rowids ids
show screen
RIGSCRIPT
rigAssert "one row a host the operation printed, in the operation's order" "$( rigVal ids )" ".. rig.example:2222 other.example:22"
rigAssert "the left pane names its columns and counts the hosts" "$( printf '%s\n' "$rigOut" | LC_ALL=C grep -c -F 'HOST' ):$( printf '%s\n' "$rigOut" | LC_ALL=C grep -c -F '2 hosts.' )" "1:1"
rigAssert "the operations called include the deploy target list once" "$( grep -c -x -F -- '--manager-deploy-target-list' "$MANAGER_SCREEN_RIG/calls" )" 1

echo "-- 3. an empty list is said, not left blank --"
rigCase empty
printf '' > "$MANAGER_SCREEN_RIG/rows.--manager-deploy-target-list"
rigScript deploy <<'RIGSCRIPT'
at @deploy-hosts
wait list 30
show screen
RIGSCRIPT
rigAssert "the empty answer names no deploy host" "$( printf '%s\n' "$rigOut" | LC_ALL=C grep -c -F 'No deploy host is named by an ssh target in this workspace.' )" 1

echo "-- 4. Deploy Projects groups the targets by project --"
rigCase projects
printf 'deploy-target\trigrepo/aa-app\trig.example:2222\t--ssh-name rig.example\n' > "$MANAGER_SCREEN_RIG/rows.--manager-deploy-target-list"
printf 'deploy-target\trigrepo/aa-app\taa2.example:23\t--ssh-name aa2.example\n' >> "$MANAGER_SCREEN_RIG/rows.--manager-deploy-target-list"
printf 'deploy-target\trigrepo/bb-app\tother.example:22\t--ssh-name other.example\n' >> "$MANAGER_SCREEN_RIG/rows.--manager-deploy-target-list"
printf 'deploy-last\trigrepo/aa-app\tfull\tfailed\t1790000000\tivy\n' >> "$MANAGER_SCREEN_RIG/rows.--manager-deploy-target-list"
printf 'deploy-source-changed\trigrepo/aa-app\n' >> "$MANAGER_SCREEN_RIG/rows.--manager-deploy-target-list"
rigScript deploy <<'RIGSCRIPT'
at @deploy-projects
wait list 30
rowids ids
show screen
keys DOWN
wait focus 30
show screen
RIGSCRIPT
rigAssert "one row a project that declares a target, in the operation's order" "$( rigVal ids )" ".. rigrepo/aa-app rigrepo/bb-app"
rigAssert "the table heads the project and its target count, and counts the projects" "$( printf '%s\n' "$rigOut" | LC_ALL=C grep -c -F 'TARGETS' ):$( printf '%s\n' "$rigOut" | LC_ALL=C grep -c -F '2 deploy projects.' )" "1:1"
rigAssert "a project deployed from here says how its last deploy ended and when, and the other says none" "$( printf '%s\n' "$rigOut" | grep -c 'rigrepo/aa-app .*failed 2026-09-21 14:13' ):$( printf '%s\n' "$rigOut" | grep -c 'rigrepo/bb-app  *1  *- ' )" "1:1"
rigAssert "the list says which project has source that changed since its ingest" "$( printf '%s\n' "$rigOut" | LC_ALL=C grep -c -E 'rigrepo/aa-app .*yes' )" 1
rigAssert "the selected project's focus names its target count" "$( printf '%s\n' "$rigOut" | LC_ALL=C grep -c -F 'targets' )" 1

echo "-- 5. a selected host shows its projects and their ssh options in the left pane --"
rigCase focus
rigScript deploy <<'RIGSCRIPT'
at @deploy-hosts
wait list 30
keys DOWN
wait focus 30
show screen
RIGSCRIPT
rigAssert "the selected host's focus names its project and ssh options" \
	"$( printf '%s\n' "$rigOut" | LC_ALL=C grep -c -F 'ssh options' ):$( printf '%s\n' "$rigOut" | LC_ALL=C grep -c -F 'rigrepo/aa-app' ):$( printf '%s\n' "$rigOut" | LC_ALL=C grep -c -F '1.2.3.4' )" "1:2:1"

echo "-- 6. a selected project shows what a deploy of it stands on, from a read of its own --"
rigCase project
printf '%s\n' 'deploy-project	rigrepo/aa-app' 'deploy-host	rig.example:2222' 'deploy-folder	data/web	/usr/local/www	rigrepo/aa-app' \
	'deploy-setting	RIG_PASS	define	rigrepo/aa-base' 'deploy-step	host/install/zz-first.txt	rigrepo/aa-base' 'deploy-step	host/install/aa-second.txt	rigrepo/aa-app' \
	'deploy-require	aa-base' 'deploy-key	rig.example:2222	found	/tmp/rig/client.key' 'deploy-key	two.example:22	missing	/tmp/rig/ssh' \
	'deploy-not-ingested	src/extra.txt' \
	'deploy-script	full	1790000000' 'deploy-run	action-8	files	running	1790003600	ivy' 'deploy-run	action-7	full	failed	1790000000	bob' 'deploy-fault	one.example:22	host/b.txt	no space is left' > "$MANAGER_SCREEN_RIG/rows.--manager-deploy-project-read"
rigScript deploy <<'RIGSCRIPT'
size 120 60
at @deploy-projects
wait list 30
keys DOWN
wait view 30
turn
show one
keys DOWN
wait view 30
turn
show two
RIGSCRIPT
rigShown(){ printf '%s\n' "$rigOut" | LC_ALL=C grep "^$1[|]" ; } ## the tag of a frame
rigAssert "the read asks for the project by its full name" "$( grep -c -x -F -- '--manager-deploy-project-read rigrepo/aa-app' "$MANAGER_SCREEN_RIG/calls" )" 1
rigAssert "its host and the time of its last script stand at the top" "$( rigShown one | LC_ALL=C grep -c 'hosts .*rig.example:2222' ):$( rigShown one | LC_ALL=C grep -c 'last script .*full, made here 2026-09-21 14:13' )" "1:1"
rigAssert "a folder stands with its place on the host" "$( rigShown one | LC_ALL=C grep -c 'data/web  *.*/usr/local/www' )" 1
rigAssert "the steps are numbered in the order they run" "$( rigShown one | LC_ALL=C sed -n 's/.* \([12]\) *host\/install\/\([a-z-]*\).*/\1 \2/p' | LC_ALL=C tr '\n' ',' )" "1 zz-first,2 aa-second,"
rigAssert "a setting stands by its name, and its value is said to be left out" "$( rigShown one | LC_ALL=C grep -c 'RIG_PASS  *.*define' ):$( rigShown one | LC_ALL=C grep -c 'The value of a setting is never shown here.' )" "1:1"
rigAssert "what the project requires stands by its name" "$( rigShown one | LC_ALL=C grep -c -E 'requires +aa-base' )" 1
rigAssert "each host's ssh key is shown found or missing with where it looked" \
	"$( rigShown one | LC_ALL=C grep -c -F 'Its ssh keys' ):$( rigShown one | LC_ALL=C grep -c -E 'rig.example:2222 +found' ):$( rigShown one | LC_ALL=C grep -c -E 'two.example:22 +missing' )" "1:1:1"
rigAssert "a source file not yet ingested stands on the page" \
	"$( rigShown one | LC_ALL=C grep -c -F 'Not yet ingested' ):$( rigShown one | LC_ALL=C grep -c -F 'src/extra.txt' )" "1:1"
rigAssert "why the last deploy failed stands with its host, its step and the reason" "$( rigShown one | grep -c 'Why its last deploy failed' ):$( rigShown one | grep -c 'one.example:22  *host/b.txt  *no space is left' )" "1:1"
rigAssert "its last deploys stand with their moment, way, end and person, the newest first" "$( rigShown one | grep -c 'Its last deploys' ):$( rigShown one | sed -n -E 's/.*(2026-09-21 [0-9:]+) +([a-z]+) +([a-z]+) +([a-z]+).*/\1 \2 \3 \4/p' | tr '\n' ',' )" "1:2026-09-21 15:13 files running ivy,2026-09-21 14:13 full failed bob,"
rigAssert "an answer that names another project is not shown as its own" "$( rigShown two | LC_ALL=C grep -c 'data/web' )" 0

echo "-- 6b. what changed since its last deploy stands on the page --"
rigCase changes
printf '%s\n' 'deploy-project	rigrepo/aa-app' 'deploy-host	rig.example:2222' \
	'deploy-compare	changed' 'deploy-change	added	step	host/install/app.2.txt (from rigrepo/aa-app)' 'deploy-file	changed	src/app.txt' \
	'deploy-commit	changed' 'deploy-uncommitted	removed	src/old name.txt' >> "$MANAGER_SCREEN_RIG/rows.--manager-deploy-project-read"
rigScript deploy <<'RIGSCRIPT'
size 120 60
at @deploy-projects
wait list 30
keys DOWN
wait view 30
turn
show one
RIGSCRIPT
rigAssert "a changed plan heads what changed and names the added step" \
	"$( rigShown one | LC_ALL=C grep -c -F 'What changed since its last deploy from here' ):$( rigShown one | LC_ALL=C grep -c -F 'host/install/app.2.txt (from rigrepo/aa-app)' )" "1:1"
rigAssert "a changed source file stands beside the changed plan" \
	"$( rigShown one | LC_ALL=C grep -c -E 'changed +file +src/app\.txt' )" 1
rigAssert "a source file that is not committed stands under its own head, with its state" \
	"$( rigShown one | grep -c -F 'Not yet committed' ):$( rigShown one | grep -c -E 'removed +src/old name\.txt' )" "1:1"

echo "-- 6c. no change, and no deploy from here to compare with, are said --"
rigCase unchanged
printf '%s\n' 'deploy-project	rigrepo/aa-app' 'deploy-host	rig.example:2222' 'deploy-compare	same' 'deploy-commit	same' >> "$MANAGER_SCREEN_RIG/rows.--manager-deploy-project-read"
rigScript deploy <<'RIGSCRIPT'
at @deploy-projects
wait list 30
keys DOWN
wait view 30
turn
show one
RIGSCRIPT
rigAssert "an unchanged plan says that nothing has changed since its last deploy from here" \
	"$( rigShown one | LC_ALL=C grep -c -F 'Nothing has changed in what it deploys since its last deploy from here.' )" 1
rigAssert "and that everything is committed" "$( rigShown one | grep -c -F 'Everything in its source is committed.' )" 1
rigCase never
printf '%s\n' 'deploy-project	rigrepo/aa-app' 'deploy-host	rig.example:2222' 'deploy-compare	none' 'deploy-commit	none' >> "$MANAGER_SCREEN_RIG/rows.--manager-deploy-project-read"
rigScript deploy <<'RIGSCRIPT'
at @deploy-projects
wait list 30
keys DOWN
wait view 30
turn
show one
RIGSCRIPT
rigAssert "a project never deployed from here says there is nothing to compare" \
	"$( rigShown one | LC_ALL=C grep -c -F 'No deploy has been started from here, so there is nothing to compare.' )" 1
rigAssert "and that its source is in no checkout" "$( rigShown one | grep -c -F 'Its source is in no git checkout that can be read here.' )" 1

echo "-- 6d. a failed deploy of the last set stands in Needs Attention --"
rigCase deployneed
printf 'block alpha Alpha_Block 1\n' > "$MANAGER_SCREEN_RIG/rows.--manager-dashboard-read"
printf 'deploy-last\trigrepo/aa-app\tfull\tfailed\t1790000000\tivy\n' >> "$MANAGER_SCREEN_RIG/rows.--manager-deploy-target-list"
printf 'deploy-last\trigrepo/bb-app\tsteps\tdone\t1790001000\tbob\n' >> "$MANAGER_SCREEN_RIG/rows.--manager-deploy-target-list"
rigScript deploy <<'RIGSCRIPT'
at @dashboard
turn
wait list 30
wait also 30
show d
keys DOWN
turn
keys ENTER
turn
wait list 30
get GONE
RIGSCRIPT
rigAssert "the Dashboard names a failed last deploy" "$( printf '%s\n' "$rigOut" | LC_ALL=C grep '^d|' | LC_ALL=C grep -c -F 'Failed Deploys' )" 1
rigAssert "it counts one project, not the one whose last deploy ended well" "$( printf '%s\n' "$rigOut" | LC_ALL=C grep '^d|' | LC_ALL=C grep -c -E 'Failed Deploys\.\.\. +1' )" 1
rigAssert "Enter on the need opens Deploy Projects on the failed project" "$( rigVal GONE.selected )" "rigrepo/aa-app"
rigCase nodeployneed
printf 'block alpha Alpha_Block 1\n' > "$MANAGER_SCREEN_RIG/rows.--manager-dashboard-read"
printf 'deploy-last\trigrepo/aa-app\tfull\tdone\t1790000000\tivy\n' >> "$MANAGER_SCREEN_RIG/rows.--manager-deploy-target-list"
printf 'deploy-last\trigrepo/bb-app\tsteps\tdone\t1790001000\tbob\n' >> "$MANAGER_SCREEN_RIG/rows.--manager-deploy-target-list"
rigScript deploy <<'RIGSCRIPT'
at @dashboard
turn
wait list 30
wait also 30
show d
RIGSCRIPT
rigAssert "with no failed last deploy the Dashboard names none" "$( printf '%s\n' "$rigOut" | LC_ALL=C grep '^d|' | LC_ALL=C grep -c -F 'Failed Deploys' )" 0

echo "-- 6e. a missing ssh key stands in Deploy Needs --"
rigCase deploykeyneed
printf 'block alpha Alpha_Block 1\n' > "$MANAGER_SCREEN_RIG/rows.--manager-dashboard-read"
printf 'deploy-key-missing\trigrepo/aa-app\trig.example:2222\n' >> "$MANAGER_SCREEN_RIG/rows.--manager-deploy-target-list"
rigScript deploy <<'RIGSCRIPT'
at @dashboard
turn
wait list 30
wait also 30
show d
keys DOWN
turn
keys ENTER
turn
wait list 30
get GONE
RIGSCRIPT
rigAssert "the Dashboard names one project whose deploy host has no ssh key" "$( printf '%s\n' "$rigOut" | LC_ALL=C grep '^d|' | LC_ALL=C grep -c -E 'Deploy Needs\.\.\. +1' )" 1
rigAssert "Enter on Deploy Needs opens Deploy Projects on the affected project" "$( rigVal GONE.selected )" "rigrepo/aa-app"

echo "-- 7. a read that fails is said on the page --"
rigCase fails
echo fail > "$MANAGER_SCREEN_RIG/mode.--manager-deploy-project-read"
rigScript deploy <<'RIGSCRIPT'
at @deploy-projects
wait list 30
keys DOWN
wait view 30
turn
show one
RIGSCRIPT
rigAssert "the page says that the project could not be read, and keeps its hosts" "$( printf '%s\n' "$rigOut" | LC_ALL=C grep -c 'could not be read' ):$( printf '%s\n' "$rigOut" | LC_ALL=C grep -c 'targets ' )" "1:1"

echo "-- 8. a deploy is started from the page: what of it, and the name of the project typed --"
rigCase starts
printf '%s\n' 'deploy-project	rigrepo/aa-app' 'deploy-host	rig.example:2222' 'deploy-host	two.example:22' 'deploy-plan	11-22' > "$MANAGER_SCREEN_RIG/rows.--manager-deploy-project-read"
printf 'deploy-task\taction-7\n' > "$MANAGER_SCREEN_RIG/rows.--manager-deploy-start"
rigScript deploy <<'RIGSCRIPT'
at @deploy-projects
wait list 30
keys DOWN
wait view 30
turn
keys p
turn
get ASKED
box ASKED
keys TAB r i g ENTER
turn
box SHORT
keys r e p o / a a - a p p BACKTAB DOWN SPACE TAB ENTER
turn
wait action 30
turn
get SAID
RIGSCRIPT
rigAssert "it names the project and every host before anything starts" "$( rigVal ASKED.dialogTitle ):$( rigShown ASKED | grep -c 'rig.example:2222, two.example:22' )" "Deploy rigrepo/aa-app:1"
rigAssert "a name typed in part starts nothing, and says so" "$( rigShown SHORT | grep -c 'nothing is deployed: the name typed is not' )" 1
rigAssert "the start names the project, what was picked and the plan that was shown, once" "$( grep -- '--manager-deploy-start' "$MANAGER_SCREEN_RIG/calls" )" "--manager-deploy-start rigrepo/aa-app files 11-22"
rigAssert "the answer names the task and where it stands" "$( rigVal SAID.notice )" "the deploy is asked: Tasks and Lines, line deploy, task action-7"

echo "-- 9. a project with no host is offered no deploy --"
rigCase hostless
echo 'deploy-project	rigrepo/aa-app' > "$MANAGER_SCREEN_RIG/rows.--manager-deploy-project-read"
rigScript deploy <<'RIGSCRIPT'
at @deploy-projects
wait list 30
keys DOWN
wait view 30
turn
keys p
turn
get SAID
RIGSCRIPT
rigAssert "the key says why, and no start is asked" "$( rigVal SAID.notice ):$( grep -c -- '--manager-deploy-start' "$MANAGER_SCREEN_RIG/calls" )" "Deploy...: it names no host to deploy to:0"

echo "-- 9b. a host without an ssh key is refused before the deploy dialog --"
rigCase misseskey
printf '%s\n' 'deploy-project	rigrepo/aa-app' 'deploy-host	rig.example:2222' 'deploy-host	two.example:22' 'deploy-plan	11-22' \
	'deploy-key	rig.example:2222	found	/tmp/rig/client.key' 'deploy-key	two.example:22	missing	/tmp/rig/ssh' > "$MANAGER_SCREEN_RIG/rows.--manager-deploy-project-read"
rigScript deploy <<'RIGSCRIPT'
at @deploy-projects
wait list 30
keys DOWN
wait view 30
turn
keys p
turn
get SAID
RIGSCRIPT
rigAssert "the key says which host has no ssh key, and opens no dialog" \
	"$( rigVal SAID.notice ):$( rigVal SAID.dialogTitle ):$( grep -c -- '--manager-deploy-start' "$MANAGER_SCREEN_RIG/calls" )" \
	"Deploy...: it has no ssh key for: two.example:22::0"

echo "-- 10. a project deployed from here can be started again in the way its last deploy used --"
rigCase again
printf '%s\n' 'deploy-project	rigrepo/aa-app' 'deploy-host	rig.example:2222' 'deploy-plan	11-22' \
	'deploy-run	action-8	files	done	1790000000	ivy' > "$MANAGER_SCREEN_RIG/rows.--manager-deploy-project-read"
printf 'deploy-task\taction-7\n' > "$MANAGER_SCREEN_RIG/rows.--manager-deploy-start"
rigScript deploy <<'RIGSCRIPT'
at @deploy-projects
wait list 30
keys DOWN
wait view 30
turn
keys g
turn
get AGAIN
box AGAIN
keys TAB r i g r e p o / a a - a p p ENTER
turn
wait action 30
turn
get SAID
RIGSCRIPT
rigAssert "g opens the deploy dialog with the last deploy's way picked" \
	"$( rigVal AGAIN.dialogTitle ):$( rigVal AGAIN.dialog )" "Deploy rigrepo/aa-app:deploy-start:part|files"
rigAssert "and the typed name starts that same way on the shown plan" \
	"$( grep -- '--manager-deploy-start' "$MANAGER_SCREEN_RIG/calls" )" "--manager-deploy-start rigrepo/aa-app files 11-22"

echo "-- 11. the output of the last deploy from here opens from its project --"
rigCase output
printf '%s\n' 'deploy-project	rigrepo/aa-app' 'deploy-host	rig.example:2222' 'deploy-plan	11-22' \
	'deploy-run	action-8	steps	done	1790000000	ivy' > "$MANAGER_SCREEN_RIG/rows.--manager-deploy-project-read"
printf '%s\n' '{"lines":[{"name":"deploy","way":"queue","limit":0,"running":[],"waiting":[]}],"tasks":[{"id":"action-8","kind":"action","line":"deploy","name":"rigrepo/aa-app","action":"deploy-steps","projects":["rigrepo/aa-app"],"state":"done","asked":"2026-09-21T14:13:00.000000Z","started":"2026-09-21T14:13:00.000000Z","ended":"2026-09-21T14:13:01.000000Z","status":0,"by":"ivy"}],"next":null}' > "$MANAGER_SCREEN_RIG/rows.--manager-task-list"
printf '%s\n' '{"task":{"id":"action-8","kind":"action","line":"deploy","name":"rigrepo/aa-app","action":"deploy-steps","projects":["rigrepo/aa-app"],"state":"done","asked":"2026-09-21T14:13:00.000000Z","started":"2026-09-21T14:13:00.000000Z","ended":"2026-09-21T14:13:01.000000Z","status":0,"by":"ivy"},"output":{"position":0,"text":"deploy output\n"}}' > "$MANAGER_SCREEN_RIG/rows.--manager-task-read action-8"
rigScript deploy <<'RIGSCRIPT'
at @deploy-projects
wait list 30
keys DOWN
wait view 30
turn
keys o
turn
wait list 30
wait view 30
get OPEN
show OPEN
RIGSCRIPT
rigAssert "o opens the deploy line at the last deploy task" "$( rigVal OPEN.path ):$( rigVal OPEN.selected )" "workspace/tasks/deploy:action-8"
rigAssert "and the task output stands there" "$( printf '%s\n' "$rigOut" | LC_ALL=C grep '^OPEN|' | LC_ALL=C grep -c -F 'deploy output' )" 1

echo "-- 11b. Sync names the uncommitted work before the project is typed again --"
rigCase sync
printf '%s\n' 'deploy-project	rigrepo/aa-app' 'deploy-host	rig.example:2222' 'deploy-plan	11-22' 'deploy-commit	changed' 'deploy-uncommitted	changed	src/changed.txt' > "$MANAGER_SCREEN_RIG/rows.--manager-deploy-project-read"
rigScript deploy <<'RIGSCRIPT'
at @deploy-projects
wait list 30
keys DOWN
wait view 30
turn
keys s
turn
get ASKED
box ASKED
RIGSCRIPT
rigAssert "Sync opens its dialog with the typed-name field" "$( rigVal ASKED.dialogTitle ):$( rigVal ASKED.dialog )" "Sync:deploy-sync:word|"
rigAssert "the dialog names the uncommitted file first" \
	"$( rigShown ASKED | LC_ALL=C grep -c -F 'Uncommitted work, stashed where it is in the way:' ):$( rigShown ASKED | LC_ALL=C grep -c -F 'src/changed.txt' )" "1:1"

echo "-- 12. Hosts lists each deploy host with its projects --"
rigCase hosts
rigScript deploy <<'RIGSCRIPT'
at @deploy-hosts
wait list 30
rowids IDS
show HOSTS
keys DOWN
wait focus 30
show PICKED
RIGSCRIPT
rigAssert "the Hosts root has one row a host" "$( rigVal IDS )" ".. rig.example:2222 other.example:22"
rigAssert "the host table counts its projects and names both hosts" \
	"$( printf '%s\n' "$rigOut" | LC_ALL=C grep '^HOSTS|' | LC_ALL=C grep -c -F 'PROJECTS' ):$( printf '%s\n' "$rigOut" | LC_ALL=C grep '^HOSTS|' | LC_ALL=C grep -c -F '2 hosts.' )" "1:1"
rigAssert "no host is called well until a check answers" \
	"$( printf '%s\n' "$rigOut" | LC_ALL=C grep '^HOSTS|' | LC_ALL=C grep -c -F 'unknown' )" 2
rigAssert "a selected host names the projects that deploy to it" \
	"$( printf '%s\n' "$rigOut" | LC_ALL=C grep '^PICKED|' | LC_ALL=C grep -c -F 'rigrepo/aa-app' )" 2

echo "-- 12b. Check now asks the host and says what it answered --"
rigCase hostcheck
printf 'host-check\trig.example:2222\treached\t1790000000\t1790000000\n' > "$MANAGER_SCREEN_RIG/rows.--manager-deploy-host-check rig.example:2222"
rigScript deploy <<'RIGSCRIPT'
at @deploy-hosts
wait list 30
keys DOWN
wait focus 30
turn
keys c
turn
wait action 30
turn
show CHECK
RIGSCRIPT
rigAssert "c checks the selected host and marks it reached" \
	"$( grep -c -F -- '--manager-deploy-host-check rig.example:2222' "$MANAGER_SCREEN_RIG/calls" ):$( printf '%s\n' "$rigOut" | LC_ALL=C grep '^CHECK|' | LC_ALL=C grep -c -F 'reached' )" "1:2"

echo "-- 12c. a host that gave no answer to its last check stands in Needs Attention --"
rigCase hostneed
printf 'block alpha Alpha_Block 1\n' > "$MANAGER_SCREEN_RIG/rows.--manager-dashboard-read"
printf 'host-check\trig.example:2222\treached\t1790000000\t1790000000\n' >> "$MANAGER_SCREEN_RIG/rows.--manager-deploy-target-list"
printf 'host-check\tother.example:22\tunknown\t1790000000\t1789900000\n' >> "$MANAGER_SCREEN_RIG/rows.--manager-deploy-target-list"
printf 'host-check\tgone.example:22\tunknown\t1790000000\t\n' >> "$MANAGER_SCREEN_RIG/rows.--manager-deploy-target-list"
rigScript deploy <<'RIGSCRIPT'
at @dashboard
turn
wait list 30
wait also 30
show d
keys DOWN
turn
keys ENTER
turn
wait list 30
get SILENT
show PAGE
RIGSCRIPT
rigAssert "the Dashboard counts the silent host that a project still names" "$( printf '%s\n' "$rigOut" | LC_ALL=C grep '^d|' | LC_ALL=C grep -c -E 'Silent Hosts\.\.\. +1' )" 1
rigAssert "Enter on the need opens Hosts on that host" "$( rigVal SILENT.selected )" "other.example:22"
rigAssert "its page says when it was asked and when it last answered" \
	"$( printf '%s\n' "$rigOut" | LC_ALL=C grep '^PAGE|' | LC_ALL=C grep -c -E 'last check.*2026-09-21 14:13' ):$( printf '%s\n' "$rigOut" | LC_ALL=C grep '^PAGE|' | LC_ALL=C grep -c -E 'last answer.*2026-09-20 10:26' )" "1:1"

if [ "$rigFailCount" -ne 0 ] ; then
	echo "⛔ MANAGER SCREEN DEPLOY TARGETS CHECK FAILED: $rigFailCount of $(( rigPassCount + rigFailCount ))" >&2
	exit 1
fi
printf 'MANAGER_SCREEN_DEPLOY_TARGETS: OK (%d assertions, offline)\n' "$rigPassCount"
