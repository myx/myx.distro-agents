#!/usr/bin/env bash
## Behavioural check on the Jira mirror of the team board: the one board write every move lands through
## leaves the item and its state in a kept queue, and a drain sends it to the item's Jira issue.
## Held, run and read:
##   1. With the board half of REFLECT_MODELS off, a move reaches the site not at all.
##   2. An item the site holds no issue for is queued, and its drain creates the issue, carrying its
##      identity label, its type label and its state label.
##   3. An item the site already holds is queued, and its drain moves its status and replaces its state
##      label, and every label a person put on the issue survives the write.
##   4. A same-state edit is no move, so it reaches the site not at all and queues nothing.
##   5. A Jira write that cannot be made never fails the board move, and its entry waits for the next pass.
##   6. A move reaches the site not at all, and leaves the item and its state in the kept queue
##      under $MMDAPP/.local/agents/board-jira-reflect/.
##   7. One drain sends the queued entry, and a second drain sends nothing more.
##   8. A create queued for a running item ends with its issue In Progress after the drain.
##   9. A drain whose caller has already run the option front still reaches the site, so the member is
##      passed in the environment and never as `--team-member`.
##  10. Five moves make no site call and leave one entry for the item.
## Offline: a fake `curl` first on PATH answers every call and records it, so no socket opens and no
## real site is reached. Temp stores only, in a temp workspace.
set -u
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigFn="$MDLT_ORIGIN/myx/myx.distro-agents/sh-scripts/DistroAgentsTools.fn.sh"
rigReflectInc="$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/atlassian/AgentsTools.BoardJiraReflect.decl.include"

rigRefuse(){
	echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1
}
[ -x "$rigFn" ] || rigRefuse "dispatcher not found: $rigFn"
[ -f "$rigReflectInc" ] || rigRefuse "the mirror step is not there, so this check would measure nothing: $rigReflectInc"

. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/rig-owner-writes.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsBoardJiraReflectCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
trap 'chmod -R u+rwX -- "$rigTmp" 2> /dev/null ; rm -rf -- "$rigTmp"' EXIT

rigPass=0 rigFail=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then
		printf '  PASS  %s\n' "$1" ; rigPass=$(( rigPass + 1 ))
	else
		printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFail=$(( rigFail + 1 ))
	fi
}

rigBin="$rigTmp/bin" ; rigHome="$rigTmp/home" ; rigSkills="$rigTmp/skills"
rigLog="$rigTmp/call.log" ; rigBodies="$rigTmp/bodies" ; rigSite="$rigTmp/site"
mkdir -p "$rigBin" "$rigHome/.agents/magic-team" "$rigBodies" "$rigSite"
for rigMember in magic-coordinator magic-developer ; do
	mkdir -p "$rigSkills/$rigMember"
	printf -- '---\nmaintainers: rig\n---\nrig identity\n' > "$rigSkills/$rigMember/$rigMember.basic.md"
done

## The fake site: one answer a call, from a file the case puts there, and every call recorded.
cat > "$rigBin/curl" <<'RIGCURL'
#!/usr/bin/env bash
set -u
rigMethod="GET" rigUrl="" rigBodyIn=""
while [ $# -gt 0 ] ; do
	case "$1" in
		-X) rigMethod="${2:-GET}" ; shift ; shift ;;
		--data-binary) rigBodyIn="${2#@}" ; shift ; shift ;;
		https://*) rigUrl="$1" ; shift ;;
		*) shift ;;
	esac
done
rigSeen="${rigUrl#https://}"
rigSeen="/${rigSeen#*/}"
rigSeen="${rigSeen%%\?*}"
printf '%s %s\n' "$rigMethod" "$rigSeen" >> "$RIG_LOG"
if [ -n "$rigBodyIn" ] && [ -f "$rigBodyIn" ] ; then
	cp -- "$rigBodyIn" "$RIG_BODIES/$( awk 'END { print NR ; }' "$RIG_LOG" )"
fi
## The site refuses a field on a transition, as the real one does: its screen carries none.
if [ "$rigMethod" = POST ] && [ -n "$rigBodyIn" ] && [ -f "$rigBodyIn" ] && [ "${rigSeen%/transitions}" != "$rigSeen" ] && grep -q '"labels"' "$rigBodyIn" ; then
	printf '{"errorMessages":[],"errors":{"labels":"Field labels cannot be set. It is not on the appropriate screen, or unknown."}}\n400'
	exit 0
fi
rigAnswer="$RIG_SITE/$( printf '%s %s' "$rigMethod" "$rigSeen" | LC_ALL=C awk '{ gsub(/[^A-Za-z0-9]/, "_") ; print ; }' )"
if [ -f "$rigAnswer" ] ; then cat -- "$rigAnswer" ; else printf '{"ok":false}\n404' ; fi
exit 0
RIGCURL
chmod +x "$rigBin/curl"
PATH="$rigBin:$PATH"
[ "$( command -v curl )" = "$rigBin/curl" ] || rigRefuse "the fake curl is not first on PATH, so this check could reach a real site"
export PATH

rigAnswer(){ ## method, path, body, [status]
	printf '%s\n%s\n' "$3" "${4:-200}" > "$rigSite/$( printf '%s %s' "$1" "$2" | LC_ALL=C awk '{ gsub(/[^A-Za-z0-9]/, "_") ; print ; }' )"
}
rigSiteReset(){
	: > "$rigLog"
	rm -f "$rigBodies"/*
	## No issue carries this item's identity label, unless a case says so.
	rigAnswer GET /rest/api/3/search/jql '{"startAt":0,"maxResults":1,"total":0,"isLast":true,"issues":[]}'
	rigAnswer GET /rest/api/3/myself '{"accountId":"rig-account"}'
	rigAnswer POST /rest/api/3/issue '{"id":"900","key":"RIGP-900"}'
	rigAnswer GET /rest/api/3/issue/RIGP-900/transitions '{"transitions":[{"id":"31","name":"To Do","to":{"name":"Backlog"}}]}'
	rigAnswer GET /rest/api/3/issue/RIGP-900 '{"key":"RIGP-900","fields":{"status":{"name":"Backlog"},"labels":["magic-item-rig-item","magic-state-blocked","magic-type-task","security"]}}'
	rigAnswer POST /rest/api/3/issue/RIGP-900/transitions '' 204
	rigAnswer PUT /rest/api/3/issue/RIGP-900 '' 204
}
rigCalls(){ ## -- the calls the site saw, on one line
	if [ ! -s "$rigLog" ] ; then printf 'none' ; return 0 ; fi
	awk '{ printf "%s%s", (callCount++ ? " | " : ""), $0 ; }' "$rigLog"
}
rigCallsReset(){ : > "$rigLog" ; rm -f "$rigBodies"/* ; }
rigDid(){ ## "METHOD path" -- how many such calls the site saw since the log was last cleared
	[ -s "$rigLog" ] || { printf '0' ; return 0 ; }
	local rigCount
	rigCount="$( grep -c -x -F -- "$1" "$rigLog" 2> /dev/null )" || rigCount=0
	case "$rigCount" in ''|*[!0-9]*) rigCount=0 ;; esac
	printf '%s' "$rigCount"
}
rigBodiesHold(){ ## text -- how many request bodies sent since the log was last cleared hold it
	local rigBodyHit=0 rigBodyOne
	for rigBodyOne in "$rigBodies"/* ; do
		[ -f "$rigBodyOne" ] || continue
		grep -q -F -- "$1" "$rigBodyOne" 2> /dev/null && rigBodyHit=$(( rigBodyHit + 1 ))
	done
	printf '%s' "$rigBodyHit"
}

## The kept queue the board write hands an item to, and the drain that sends it later.
rigQueueFolder(){ printf '%s' "$rigDir/ws/.local/agents/board-jira-reflect" ; }
rigQueueFiles(){ ## -- the entries sitting directly in the kept queue, one on a line
	local rigQueue
	rigQueue="$( rigQueueFolder )"
	[ -d "$rigQueue" ] || return 0
	find "$rigQueue" -maxdepth 1 -type f 2> /dev/null
}
rigQueueHits(){ ## text -- how many queue entries hold it, case folded
	local rigQueueHit=0 rigQueueOne
	while IFS= read -r rigQueueOne ; do
		[ -z "$rigQueueOne" ] && continue
		LC_ALL=C grep -q -i -F -- "$1" "$rigQueueOne" 2> /dev/null && rigQueueHit=$(( rigQueueHit + 1 ))
	done <<< "$( rigQueueFiles )"
	printf '%s' "$rigQueueHit"
}

rigScenario(){ ## name
	rigDir="$rigTmp/$1" ; rigStore="$rigDir/store"
	## The owner-writes fixture reads its store through rigWs and rigData, so a case that seeds the board
	## through the owner needs both: without them the fixture writes outside the rig and the seed is lost.
	rigWs="$rigDir/ws" ; rigData="$rigStore"
	mkdir -p "$rigDir/ws/.local/.agents" "$rigDir/ws/.local/temp"
	rigSiteReset
}
rigOp(){ ## result file, then the operation and its arguments; stdin is the caller's
	local rigResult="$1" ; shift
	env -i MDAT_WORKSPACE_MODE=team-rig HOME="$rigHome" PATH="$PATH" MMDAPP="$rigDir/ws" MDAT_DATA_ROOT="$rigStore" \
		MDLT_ORIGIN="$MDLT_ORIGIN" MDAT_SKILLSET_ROOT="$rigSkills" MDAT_SPAWN_AGENT=magic-coordinator \
		JIRA_SITE=rig.invalid JIRA_USER=us@rig.invalid JIRA_API_TOKEN=rig-token \
		REFLECT_MODELS="$rigModels" REFLECT_JIRA_PROJECT=RIGP \
		RIG_LOG="$rigLog" RIG_BODIES="$rigBodies" RIG_SITE="$rigSite" RIG_TMP="$rigTmp" RIG_FN="$rigFn" \
		bash -c '
			case "$MMDAPP" in "$RIG_TMP"/*) ;; *) echo "RIG-GUARD: MMDAPP outside the rig tree" >&2 ; exit 99 ;; esac
			case "$MDAT_DATA_ROOT" in "$RIG_TMP"/*) ;; *) echo "RIG-GUARD: MDAT_DATA_ROOT outside the rig tree" >&2 ; exit 99 ;; esac
			cd "$MMDAPP" && exec bash "$RIG_FN" "$@"
		' rig "$@" > "$rigResult" 2> "$rigResult.err"
	printf '%s' "$?" > "$rigResult.rc"
}
## The drain: one pass of the kept queue, sending what a board write left there. It is the step the schedule
## pass runs, and the one call the cases below make. With `fronted`, the caller's own option front has already
## run, the state in which the flag form of the member was refused.
rigDrain(){ ## result file, [fronted]
	local rigResult="$1" rigFronted="${2:-}" rigDrainEnv=()
	[ -z "$rigFronted" ] || rigDrainEnv=( agentsCommonFronted=1 )
	env -i MDAT_WORKSPACE_MODE=team-rig HOME="$rigHome" PATH="$PATH" MMDAPP="$rigDir/ws" MDAT_DATA_ROOT="$rigStore" \
		MDLT_ORIGIN="$MDLT_ORIGIN" MDAT_SKILLSET_ROOT="$rigSkills" MDAT_SPAWN_AGENT=magic-coordinator \
		JIRA_SITE=rig.invalid JIRA_USER=us@rig.invalid JIRA_API_TOKEN=rig-token \
		REFLECT_MODELS="$rigModels" REFLECT_JIRA_PROJECT=RIGP \
		RIG_LOG="$rigLog" RIG_BODIES="$rigBodies" RIG_SITE="$rigSite" RIG_TMP="$rigTmp" ${rigDrainEnv[@]+${rigDrainEnv[@]}} \
		bash -c '
			case "$MMDAPP" in "$RIG_TMP"/*) ;; *) echo "RIG-GUARD: MMDAPP outside the rig tree" >&2 ; exit 99 ;; esac
			case "$MDAT_DATA_ROOT" in "$RIG_TMP"/*) ;; *) echo "RIG-GUARD: MDAT_DATA_ROOT outside the rig tree" >&2 ; exit 99 ;; esac
			cd "$MMDAPP" || exit 99
			. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/atlassian/AgentsTools.BoardJiraReflect.decl.include" || exit 98
			AgentsToolsBoardJiraReflectDrain
		' rig > "$rigResult" 2> "$rigResult.err"
	printf '%s' "$?" > "$rigResult.rc"
}
rigSeed(){ ## state -- one item already on the board, in that state
	rigBoardStates "$rigStore" "$1"
	printf -- '---\ntype: task\n---\nrig body\n' | rigOwnerBoardPut "$1" "$rigItem"
}
rigItem="task-20261014T0201Z-Rig-Mirror.md"

echo "-- 1. with the board half off, a move reaches the site not at all --"
rigScenario off
rigModels="none"
rigSeed parked
rigOp "$rigDir/a" --intern-op-board-upsert-move-edit running "$rigItem" --from-state:parked --context rig
rigAssert "the board move lands"                             "$( cat "$rigDir/a.rc" )" 0
rigAssert "and the site was never called"                    "$( rigCalls )" "none"

echo "-- 2. an item the site holds no issue for is queued, and its drain creates the issue with its three labels --"
rigScenario create
rigModels="jira+none"
rigAnswer GET /rest/api/3/issue/RIGP-900/transitions '{"transitions":[{"id":"31","name":"To Do","to":{"name":"Backlog"}},{"id":"41","name":"Start","to":{"name":"In Progress"}}]}'
printf -- '---\ntype: task\n---\nrig body\n' | rigOp "$rigDir/b" --intern-op-board-upsert-move-edit running "$rigItem" --create --upsert-from-stdin --context rig
rigAssert "the create lands on the board"                    "$( cat "$rigDir/b.rc" ):$( [ -f "$rigStore/board/running/$rigItem" ] && printf yes || printf no )" "0:yes"
rigAssert "and the create itself reaches the site not at all"  "$( rigCalls )" "none"
rigCallsReset
rigDrain "$rigDir/b.drain"
rigAssert "one drain runs"                                   "$( cat "$rigDir/b.drain.rc" )" 0
rigAssert "and the site saw the create, then the transition of the new issue" "$( rigCalls )" "GET /rest/api/3/myself | POST /rest/api/3/issue | GET /rest/api/3/issue/RIGP-900/transitions | POST /rest/api/3/issue/RIGP-900/transitions"
rigAssert "the new issue's transition is the one leading to In Progress" "$( rigBodiesHold '"id":"41"' )" 1
rigAssert "the create carries the identity label, lower case and no .md" "$( rigBodiesHold '"magic-item-task-20261014t0201z-rig-mirror"' )" 1
rigAssert "the create carries the type label"                "$( rigBodiesHold '"magic-type-task"' )" 1
rigAssert "the create carries this state's label"            "$( rigBodiesHold '"magic-state-running"' )" 1

echo "-- 2b. a create queued in a Backlog state is left in Backlog --"
rigScenario createbacklog
rigModels="jira+none"
printf -- '---\ntype: task\n---\nrig body\n' | rigOp "$rigDir/b2" --intern-op-board-upsert-move-edit pending "$rigItem" --create --upsert-from-stdin --context rig
rigCallsReset
rigDrain "$rigDir/b2.drain"
rigAssert "the drain saw the create, and no transition"       "$( rigCalls )" "GET /rest/api/3/myself | POST /rest/api/3/issue"

echo "-- 3. a queued move transitions the issue and replaces its state label --"
rigScenario transition
rigModels="jira+none"
rigSeed parked
rigAnswer GET /rest/api/3/search/jql '{"startAt":0,"maxResults":1,"total":1,"isLast":true,"issues":[{"key":"RIGP-900","fields":{"status":{"name":"Backlog"},"summary":"rig","issuetype":{"name":"Task"}}}]}'
rigAnswer GET /rest/api/3/issue/RIGP-900/transitions '{"transitions":[{"id":"31","name":"To Do","to":{"name":"Backlog"}},{"id":"41","name":"Start","to":{"name":"In Progress"}}]}'
rigCallsReset
rigOp "$rigDir/c" --intern-op-board-upsert-move-edit running "$rigItem" --from-state:parked --context rig
rigAssert "the board move lands"                             "$( cat "$rigDir/c.rc" )" 0
rigAssert "and the move itself reaches the site not at all"   "$( rigCalls )" "none"
rigCallsReset
rigDrain "$rigDir/c.drain"
rigAssert "the drain saw the search, the issue's labels, the transition, then the label update" "$( rigCalls )" \
	"GET /rest/api/3/search/jql | GET /rest/api/3/issue/RIGP-900 | GET /rest/api/3/issue/RIGP-900/transitions | POST /rest/api/3/issue/RIGP-900/transitions | PUT /rest/api/3/issue/RIGP-900"
rigAssert "the transition is the one leading to In Progress" "$( rigBodiesHold '"id":"41"' )" 1
## The site refuses a field on a transition, so exactly one body carries labels: the update that follows it.
rigAssert "and one body carries labels, the update and not the transition" "$( rigBodiesHold '"labels"' )" 1
rigAssert "the update keeps the label a person put there"    "$( rigBodiesHold '"security"' )" 1
rigAssert "and carries this state's label"                   "$( rigBodiesHold '"magic-state-running"' )" 1
rigAssert "and not the state label it replaced"              "$( rigBodiesHold '"magic-state-blocked"' )" 0

echo "-- 4. a same-state edit is no move, so the site is left alone and nothing is queued --"
rigScenario edit
rigModels="jira+none"
rigSeed running
rigCallsReset
rigOp "$rigDir/d" --intern-op-board-upsert-move-edit running "$rigItem" --from-state:running --header:upsert:status:rig-mark --context rig
rigAssert "the edit lands"                                   "$( cat "$rigDir/d.rc" ):$( grep -c '^status: rig-mark$' "$rigStore/board/running/$rigItem" || : )" "0:1"
rigAssert "and the site was never called"                    "$( rigCalls )" "none"
rigAssert "and nothing is queued"                            "$( rigQueueFiles | awk 'END { print NR + 0 ; }' )" "0"

echo "-- 5. a site fault on the Jira write never fails the board move, and its entry waits --"
rigScenario refused
rigModels="jira+none"
rigSeed parked
rigAnswer GET /rest/api/3/search/jql '{"startAt":0,"maxResults":1,"total":1,"isLast":true,"issues":[{"key":"RIGP-900","fields":{"status":{"name":"In Progress"},"summary":"rig","issuetype":{"name":"Task"}}}]}'
## The issue sits In Progress while the item moves to a Backlog state, so a transition is sent and refused.
rigAnswer GET /rest/api/3/issue/RIGP-900 '{"key":"RIGP-900","fields":{"status":{"name":"In Progress"},"labels":["magic-item-rig-item","magic-state-parked","magic-type-task","security"]}}'
rigAnswer POST /rest/api/3/issue/RIGP-900/transitions '{"errorMessages":["the site is unwell"]}' 500
rigCallsReset
rigOp "$rigDir/e" --intern-op-board-upsert-move-edit blocked "$rigItem" --from-state:parked --context rig
rigAssert "the board move stands"                            "$( cat "$rigDir/e.rc" ):$( [ -f "$rigStore/board/blocked/$rigItem" ] && printf yes || printf no )" "0:yes"
rigAssert "the item left the state it was in"                 "$( [ -e "$rigStore/board/parked/$rigItem" ] && printf left || printf gone )" gone
rigDrain "$rigDir/e.drain"
rigAssert "the drain says the issue was not moved"           "$( grep -c -F "its issue RIGP-900 was not" "$rigDir/e.drain.err" || : )" 1
rigAssert "and its entry stays for the next pass"             "$( rigQueueFiles | awk 'END { print NR + 0 ; }' )" "1"

echo "-- 6. a move reaches the site not at all, and hands the item to the kept queue --"
rigScenario queued
rigModels="jira+none"
rigSeed parked
rigOp "$rigDir/f" --intern-op-board-upsert-move-edit running "$rigItem" --from-state:parked --context rig
rigAssert "the board move lands"                            "$( cat "$rigDir/f.rc" )" 0
rigAssert "and the move itself reaches the site not at all"  "$( rigCalls )" "none"
rigAssert "and the queue holds the item"                     "$( rigQueueHits 'task-20261014T0201Z-Rig-Mirror' )" 1
rigAssert "and the state it moved to"                        "$( rigQueueHits 'running' )" 1

echo "-- 7. one drain sends the queued move, and a second drain sends nothing more --"
rigScenario drained
rigModels="jira+none"
rigSeed parked
rigAnswer GET /rest/api/3/search/jql '{"startAt":0,"maxResults":1,"total":1,"isLast":true,"issues":[{"key":"RIGP-900","fields":{"status":{"name":"Backlog"},"summary":"rig","issuetype":{"name":"Task"}}}]}'
rigAnswer GET /rest/api/3/issue/RIGP-900/transitions '{"transitions":[{"id":"31","name":"To Do","to":{"name":"Backlog"}},{"id":"41","name":"Start","to":{"name":"In Progress"}}]}'
rigCallsReset
rigOp "$rigDir/g" --intern-op-board-upsert-move-edit running "$rigItem" --from-state:parked --context rig
rigAssert "the board move lands"                            "$( cat "$rigDir/g.rc" )" 0
rigAssert "and the move itself reaches the site not at all"  "$( rigCalls )" "none"
rigAssert "and it leaves its entry in the queue"              "$( rigQueueHits 'task-20261014T0201Z-Rig-Mirror' )" 1
rigCallsReset
rigDrain "$rigDir/g.drain1"
rigAssert "one drain runs"                                   "$( cat "$rigDir/g.drain1.rc" )" 0
rigAssert "and it transitions the issue"                     "$( rigDid 'POST /rest/api/3/issue/RIGP-900/transitions' )" 1
rigAssert "by the transition leading to In Progress"         "$( rigBodiesHold '"id":"41"' )" 1
rigAssert "and the update carries this state's label"        "$( rigBodiesHold '"magic-state-running"' )" 1
rigDrainSaw="$( rigCalls )"
rigDrain "$rigDir/g.drain2"
rigAssert "a second drain runs"                               "$( cat "$rigDir/g.drain2.rc" )" 0
rigAssert "and sends nothing more"                            "$( rigCalls )" "$rigDrainSaw"

echo "-- 8. a create queued for a running item ends with its issue In Progress after the drain --"
rigScenario createdrained
rigModels="jira+none"
rigAnswer GET /rest/api/3/issue/RIGP-900/transitions '{"transitions":[{"id":"31","name":"To Do","to":{"name":"Backlog"}},{"id":"41","name":"Start","to":{"name":"In Progress"}}]}'
rigCallsReset
printf -- '---\ntype: task\n---\nrig body\n' | rigOp "$rigDir/h" --intern-op-board-upsert-move-edit running "$rigItem" --create --upsert-from-stdin --context rig
rigAssert "the create lands on the board"                    "$( cat "$rigDir/h.rc" ):$( [ -f "$rigStore/board/running/$rigItem" ] && printf yes || printf no )" "0:yes"
rigAssert "and the create itself reaches the site not at all" "$( rigCalls )" "none"
rigAssert "and the queue holds the item"                      "$( rigQueueHits 'task-20261014T0201Z-Rig-Mirror' )" 1
rigCallsReset
rigDrain "$rigDir/h.drain1"
rigAssert "one drain runs"                                    "$( cat "$rigDir/h.drain1.rc" )" 0
rigAssert "and it creates the issue"                          "$( rigDid 'POST /rest/api/3/issue' )" 1
rigAssert "and moves it to In Progress"                       "$( rigDid 'POST /rest/api/3/issue/RIGP-900/transitions' )" 1
rigAssert "by the transition leading there"                   "$( rigBodiesHold '"id":"41"' )" 1

echo "-- 9. a drain whose caller has already run the option front still reaches the site --"
## The option front takes a `--team-member` pair as if it stood first. Where it has already run in the
## calling shell, that flag is read as the member itself and the bare-name gate refuses it. The member
## travels in the environment instead, so the same call runs in both states.
rigScenario fronted
rigModels="jira+none"
rigSeed parked
rigAnswer GET /rest/api/3/search/jql '{"startAt":0,"maxResults":1,"total":1,"isLast":true,"issues":[{"key":"RIGP-900","fields":{"status":{"name":"Backlog"},"summary":"rig","issuetype":{"name":"Task"}}}]}'
rigAnswer GET /rest/api/3/issue/RIGP-900/transitions '{"transitions":[{"id":"31","name":"To Do","to":{"name":"Backlog"}},{"id":"41","name":"Start","to":{"name":"In Progress"}}]}'
rigCallsReset
rigOp "$rigDir/i" --intern-op-board-upsert-move-edit running "$rigItem" --from-state:parked --context rig
rigCallsReset
rigDrain "$rigDir/i.drain" fronted
rigAssert "the drain runs"                                    "$( cat "$rigDir/i.drain.rc" )" 0
rigAssert "and no call is refused as a bare name"             "$( grep -c -F 'must be a bare name' "$rigDir/i.drain.err" || : )" 0
rigAssert "and the issue is transitioned"                     "$( rigDid 'POST /rest/api/3/issue/RIGP-900/transitions' )" 1
rigAssert "and the state label follows"                       "$( rigBodiesHold '"magic-state-running"' )" 1

echo "-- 10. five moves make no site call and leave one entry for the item --"
rigScenario five
rigModels="jira+none"
rigSeed parked
rigCallsReset
for rigRound in 1 2 3 4 5 ; do
	rigOp "$rigDir/j$rigRound" --intern-op-board-upsert-move-edit running "$rigItem" --from-state:parked --context rig
	rigOp "$rigDir/j$rigRound.back" --intern-op-board-upsert-move-edit parked "$rigItem" --from-state:running --context rig
done
rigAssert "every move landed"                                 "$( cat "$rigDir"/j*.rc | LC_ALL=C tr -d '\n' )" "0000000000"
rigAssert "and no move reached the site"                      "$( rigCalls )" "none"
rigAssert "and the queue holds one entry for the item"         "$( rigQueueFiles | awk 'END { print NR + 0 ; }' )" "1"
rigAssert "and it names the last state the item stood in"      "$( rigQueueHits 'parked' )" "1"

echo "-- 11. a status asked with a backslash is compared as written --"
rigScenario backslash
rigModels="none"
rigAnswer GET /rest/api/3/issue/RIGP-900/transitions '{"transitions":[{"id":"51","name":"Hold","to":{"name":"RigState"}}]}'
rigFn="$MDLT_ORIGIN/myx/myx.distro-agents/sh-scripts/DistroAgentsAtlassian.fn.sh"
rigOp "$rigDir/k.plain" --jira-issue-transition RIGP-900 --to-status 'RigState'
rigAssert "the name as the site has it transitions"           "$( rigDid 'POST /rest/api/3/issue/RIGP-900/transitions' )" 1
rigCallsReset
rigOp "$rigDir/k" --jira-issue-transition RIGP-900 --to-status 'Rig\State'
rigAssert "a name that differs by a backslash is refused"     "$( cat "$rigDir/k.rc" )" 1
rigAssert "and the issue is not transitioned"                 "$( rigDid 'POST /rest/api/3/issue/RIGP-900/transitions' )" 0

if [ "$rigFail" -ne 0 ] ; then
	echo "⛔ BOARD JIRA REFLECT CHECK FAILED: $rigFail of $(( rigPass + rigFail )) assertion(s)" >&2 ; exit 1
fi
printf 'BOARD_JIRA_REFLECT: OK (%d assertions, offline, fake site only)\n' "$rigPass"
