#!/usr/bin/env bash
## Behavioural check on --manager-build-start: the ingest, the index and the whole build as tasks on the line `build`.
## Held: each way runs its own command, a builder that failed makes the task fail and is named in its output, what is refused leaves no task,
## and a build and a deploy never start while the other is under way. A made-up workspace with builders of its own. No host is contacted.
set -u
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set}"
rigSource="$MDLT_ORIGIN/myx/myx.distro-source/sh-scripts"
rigRefuse(){ echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1 ; }
[ -f "$rigSource/DistroSourceTools.fn.sh" ] || rigRefuse "the source tool is not at the origin this workspace resolves: $rigSource"
command -v python3 > /dev/null || rigRefuse "this machine has no python3"
. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/rig-distro-workspace.include.sh" || exit 1
rigTmp="$( rigDistroTmp AgentsManagerBuildStartCheck )" || exit 1
trap 'touch "$rigTmp/go" ; rm -rf -- "$rigTmp"' EXIT
rigWs="$rigTmp/ws"
mkdir -p "$rigTmp/home/.ssh"
: > "$rigTmp/home/.ssh/client.key"
rigDistroWorkspace "$rigWs" rigrepo || rigRefuse "the rig workspace could not be made"
rigDistroProject "$rigWs" rigrepo aa-tool ''
rigDistroProject "$rigWs" rigrepo bb-app 'Provides: \
	deploy-ssh-target:one.example:22 \
'
## A builder that says it ran, and fails while the file `broken` stands.
mkdir -p "$rigWs/source/rigrepo/aa-tool/builders/source-prepare"
printf '%s\n' '#!/usr/bin/env bash' "echo ran >> '$rigTmp/builder.calls'" "[ ! -f '$rigTmp/broken' ] || { echo 'the lamp is broken' >&2 ; return 3 ; }" > "$rigWs/source/rigrepo/aa-tool/builders/source-prepare/1500-rig-lamp.sh"
chmod +x "$rigWs/source/rigrepo/aa-tool/builders/source-prepare/1500-rig-lamp.sh"
: > "$rigTmp/builder.calls"

rigPasses=0 rigFails=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then
		printf '  PASS  %s\n' "$1" ; rigPasses=$(( rigPasses + 1 ))
	else
		printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFails=$(( rigFails + 1 ))
	fi
}
rigPath="$( rigDistroPath )" || rigRefuse "no myx.common on PATH, which the source scan needs"
rigRun(){ ## the words of an operation of the source console -- rc in rigRc, stdout in out, stderr in err
	rigRc=0
	( cd "$rigWs" && env -i MDAT_WORKSPACE_MODE=team-rig HOME="$rigTmp/home" PATH="$rigPath" MMDAPP="$rigWs" MDLT_ORIGIN="$MDLT_ORIGIN" MDLT_OPTION="--run-from-path $MDLT_ORIGIN" \
		bash "$rigSource/DistroSourceTools.fn.sh" "$@" ) > "$rigTmp/out" 2> "$rigTmp/err" < /dev/null || rigRc=$?
}
rigRunner(){ ## an operation of the runner of tasks, its words
	( cd "$rigWs" && MMDAPP="$rigWs" python3 -B "$MDLT_ORIGIN/myx/myx.distro-source/sh-lib/runner/SourceRunner.py" "$@" ) < /dev/null
}
rigTasks(){ ## how many tasks the runner holds
	rigRunner --task-list | python3 -c 'import json, sys ; print(len(json.load(sys.stdin)))'
}
rigBuild(){ ## way -- starts it, and waits for its end: its id in rigTask, its record in `task`, its output in `said`
	local buildWait=0
	rigRun --manager-build-start "$1"
	rigTask="$( awk -F'\t' '$1 == "build-task" { print $2 ; }' "$rigTmp/out" )"
	: > "$rigTmp/task" ; : > "$rigTmp/said"
	[ -n "$rigTask" ] || return 0
	while [ "$buildWait" -lt 400 ] ; do
		rigRunner --task-read "$rigTask" > "$rigTmp/task" 2>&1
		grep -q -E '"state": "(waiting|running)"' "$rigTmp/task" || break
		sleep 0.5 ; buildWait=$(( buildWait + 1 ))
	done
	rigRunner --task-output "$rigTask" -65536 | python3 -c 'import json, sys ; print(json.load(sys.stdin)["text"])' > "$rigTmp/said"
}
rigFact(){ ## the name of a fact of that record -- its value
	python3 -c 'import json, sys ; print(json.load(open(sys.argv[1])).get(sys.argv[2]))' "$rigTmp/task" "$1" 2>&1 | sed -n '$p'
}
rigBuilt(){ ## how many times the builder ran
	awk 'END { print NR }' "$rigTmp/builder.calls"
}

echo "-- 1. what is refused starts nothing --"
for rigWords in "" "all" "ingest more" ; do
	rigRun --manager-build-start $rigWords
	rigAssert "refused with the syntax: [$rigWords]" "$rigRc $( grep -c -F 'syntax is --manager-build-start ingest|index|distro' "$rigTmp/err" )" "1 1"
done
rigAssert "and no task came of it" "$( rigTasks )" 0

echo "-- 2. each way runs its own command --"
rigBefore="$( [ -f "$rigWs/.local/source-cache/sources/rigrepo/bb-app/project.inf" ] && echo in || echo out )"
rigBuild ingest
rigAssert "the start answers with its task, in one line" "$rigRc ${rigTask%%-*} $(( $( wc -l < "$rigTmp/out" ) ))" "0 action 1"
rigAssert "the ingest ran on the line build and is done, with no builder run" "$( rigFact line ) $( rigFact state ) $( rigBuilt )" "build done 0"
rigAssert "the record says by whom and how" "$( rigFact by ) $( rigFact action ) $( rigFact trigger )" "$( id -un ) build-ingest console"
rigAssert "and the source is taken in, which it was not before" "$rigBefore $( [ -f "$rigWs/.local/source-cache/sources/rigrepo/bb-app/project.inf" ] && echo in || echo out )" "out in"
rigBuild index
rigAssert "the index runs the builders that prepare the source" "$( rigFact state ) $( rigBuilt ) $( [ -d "$rigWs/distro" ] && echo built || echo none )" "done 1 none"
rigBuild distro
rigAssert "the whole build runs them too, and makes what a deploy sends" "$( rigFact state ) $( rigBuilt ) $( [ -d "$rigWs/distro" ] && echo built || echo none )" "done 2 built"

echo "-- 3. a builder that failed --"
touch "$rigTmp/broken"
for rigWay in index distro ; do
	rigBuild "$rigWay"
	rigAssert "the task ends as failed: $rigWay" "$( rigFact state )" failed
	rigAssert "and its last lines name the project, the file and what is wrong: $rigWay" "$( tail -3 "$rigTmp/said" | grep -c -E 'rigrepo/aa-tool .*1500-rig-lamp.sh: builder failed with status 3' )" 1
done
rigBuild ingest
rigAssert "an ingest runs no builder, so it does not fail for one" "$( rigFact state )" done
rm -f "$rigTmp/broken"
rigBuild index
rigAssert "once it is repaired, the next build is done" "$( rigFact state )" done

echo "-- 4. a build and a deploy do not meet --"
printf '#!/bin/sh\nwhile [ ! -f "%s/go" ] ; do sleep 0.2 ; done\n' "$rigTmp" > "$rigTmp/holds.sh" ; chmod +x "$rigTmp/holds.sh"
rigRun --manager-deploy-project-read rigrepo/bb-app
rigPlan="$( awk -F'\t' '$1 == "deploy-plan" { print $2 ; }' "$rigTmp/out" )"
rigHeld="$( rigRunner --task-put build -- "$rigTmp/holds.sh" )"
rigRun --manager-deploy-start rigrepo/bb-app steps "$rigPlan"
rigAssert "a deploy is refused while a build is under way" "$rigRc $( grep -c 'a build is under way' "$rigTmp/err" )" "1 1"
rigRunner --task-stop "$rigHeld" test > /dev/null
rigRunner --line-set deploy queue
rigHeld="$( rigRunner --task-put deploy -- "$rigTmp/holds.sh" )"
rigBefore="$( rigTasks )"
rigRun --manager-build-start ingest
rigAssert "a build is refused while a deploy is under way, and leaves no task" "$rigRc $( grep -c 'a deploy is under way' "$rigTmp/err" ) $(( $( rigTasks ) - rigBefore ))" "1 1 0"
rigRunner --task-stop "$rigHeld" test > /dev/null
rigBuild ingest
rigAssert "and starts once the deploy has ended" "$rigRc $( rigFact state )" "0 done"

echo "-- 5. the help pair names it --"
rigHelp="$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/help/Help.DistroAgentsTools"
rigAssert "the syntax is echoed and documented once each" \
	"$( grep -c -x -F -e 'echo "📘 syntax: DistroAgentsTools.fn.sh --manager-build-start ingest|index|distro" >&2' "$rigHelp.exec.include" ) $( grep -c -x -F -e '📘 syntax: DistroAgentsTools.fn.sh --manager-build-start ingest|index|distro' "$rigHelp.help.md" )" "1 1"

if [ "$rigFails" -ne 0 ] ; then
	echo "⛔ MANAGER BUILD START CHECK FAILED: $rigFails of $(( rigPasses + rigFails ))" >&2
	exit 1
fi
printf 'MANAGER_BUILD_START: OK (%d assertions, offline)\n' "$rigPasses"
