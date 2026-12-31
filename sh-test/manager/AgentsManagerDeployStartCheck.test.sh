#!/usr/bin/env bash
## Behavioural check on --manager-deploy-start: one deploy of one project as a task on the line `deploy`, after its plan.
## Held: only the plan that was shown is started, what is refused leaves no task, a deploy reaches each host of its project,
## one that failed on a host ends as failed, and the two reads tell the last ones. A stand-in for ssh takes what would go to a host. No host is contacted.
set -u
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set}"
rigDeploy="$MDLT_ORIGIN/myx/myx.distro-deploy/sh-scripts"
rigRefuse(){ echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1 ; }
[ -f "$rigDeploy/DistroDeployTools.fn.sh" ] || rigRefuse "the deploy tool is not at the origin this workspace resolves: $rigDeploy"
command -v python3 > /dev/null || rigRefuse "this machine has no python3"
. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/rig-distro-workspace.include.sh" || exit 1
rigTmp="$( rigDistroTmp AgentsManagerDeployStartCheck )" || exit 1
trap 'rm -rf -- "$rigTmp"' EXIT
rigWs="$rigTmp/ws" ; rigHome="$rigTmp/home" ; rigStub="$rigTmp/stub"
mkdir -p "$rigHome/.ssh" "$rigStub"
: > "$rigHome/.ssh/client.key"
rigDistroWorkspace "$rigWs" rigrepo || rigRefuse "the rig workspace could not be made"
rigProject=rigrepo/bb-app
rigBody='Provides: \
	deploy-ssh-target:one.example:2222 \
	deploy-ssh-target:two.example:22 \
	image-install:exec-update-before:host/install/app.1.txt \
'
rigDistroProject "$rigWs" rigrepo bb-app "$rigBody"
rigDistroProject "$rigWs" rigrepo cc-plain ''
mkdir -p "$rigWs/source/$rigProject/host/install" && printf 'echo step\n' > "$rigWs/source/$rigProject/host/install/app.1.txt"
printf 'will go\n' > "$rigWs/source/$rigProject/removed.txt"
## The stand-in keeps its words and what it was given, and refuses the host named in `down`.
printf '%s\n' '#!/bin/sh' "printf '%s\\n' \"\$*\" >> '$rigTmp/ssh.calls'" "cat | gunzip >> '$rigTmp/ssh.given'" "read -r downHost < '$rigTmp/down'" 'case "$*" in *"$downHost"*) echo "no way to $downHost" >&2 ; exit 255 ;; esac' > "$rigStub/ssh"
chmod +x "$rigStub/ssh"
echo nowhere.example > "$rigTmp/down"
: > "$rigTmp/ssh.calls"

rigPasses=0 rigFails=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then
		printf '  PASS  %s\n' "$1" ; rigPasses=$(( rigPasses + 1 ))
	else
		printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFails=$(( rigFails + 1 ))
	fi
}
rigPath="$rigStub:$( rigDistroPath )" || rigRefuse "no myx.common on PATH, which the source scan needs"
rigRun(){ ## the words of an operation of the deploy console -- rc in rigRc, stdout in out, stderr in err
	rigRc=0
	( cd "$rigWs" && env -i MDAT_WORKSPACE_MODE=team-rig HOME="$rigHome" PATH="$rigPath" MMDAPP="$rigWs" MDLT_ORIGIN="$MDLT_ORIGIN" MDLT_OPTION="--run-from-path $MDLT_ORIGIN" \
		bash "$rigDeploy/DistroDeployTools.fn.sh" "$@" ) > "$rigTmp/out" 2> "$rigTmp/err" < /dev/null || rigRc=$?
}
rigPlan(){ ## project -- the digest of its plan, as the read gives it
	rigRun --manager-deploy-project-read "$1"
	awk -F'\t' '$1 == "deploy-plan" { print $2 ; }' "$rigTmp/out"
}
rigTasks(){ ## how many tasks the runner holds
	rigRun --manager-task-list
	python3 -c 'import json, sys ; print(len(json.load(sys.stdin)["tasks"]))' < "$rigTmp/out" 2>&1 | sed -n '$p'
}
rigEnded(){ ## task -- its record once it has ended, in `task`
	local endedWait=0
	while [ "$endedWait" -lt 240 ] ; do
		( cd "$rigWs" && MMDAPP="$rigWs" python3 -B "$MDLT_ORIGIN/myx/myx.distro-source/sh-lib/runner/SourceRunner.py" --task-read "$1" ) > "$rigTmp/task" 2>&1
		grep -q -E '"state": "(waiting|running)"' "$rigTmp/task" || return 0
		sleep 0.5 ; endedWait=$(( endedWait + 1 ))
	done
}
rigFact(){ ## the name of a fact of that record -- its value
	python3 -c 'import json, sys ; print(json.load(open(sys.argv[1])).get(sys.argv[2]))' "$rigTmp/task" "$1" 2>&1 | sed -n '$p'
}

echo "-- 1. what is refused starts nothing --"
rigShown="$( rigPlan "$rigProject" )"
rigAssert "the read of a project with a host names its plan" "$( printf '%s\n' "$rigShown" | grep -c -E '^[0-9]+-[0-9]+$' )" 1
rigAssert "and no deploy, where none was started" "$( grep -c -E '^deploy-(run|fault)' "$rigTmp/out" )" 0
rigAssert "and before any deploy from here it says there is nothing to compare" \
	"$( awk -F'\t' '$1 == "deploy-compare" { print $2 ; }' "$rigTmp/out" )" "none"
rigAssert "a project with no host has none" "$( rigPlan rigrepo/cc-plain )" ""
rigRun --manager-deploy-start "$rigProject" full 1-1
rigAssert "a plan other than the one that stands is refused" "$rigRc $( grep -c 'is not the one that was shown' "$rigTmp/err" )" "1 1"
rigRun --manager-deploy-start "$rigProject" all "$rigShown"
rigAssert "a way there is not is refused with the syntax" "$rigRc $( grep -c -F 'syntax is --manager-deploy-start <project> files|steps|full <plan>' "$rigTmp/err" )" "1 1"
rigRun --manager-deploy-start rigrepo/cc-plain full "$rigShown"
rigAssert "a project that names no host is refused" "$rigRc $( grep -c 'names no host' "$rigTmp/err" )" "1 1"
rigRun --manager-deploy-start rigrepo/none full "$rigShown"
rigAssert "a project there is not is refused" "$rigRc $( grep -c 'no source project of that name' "$rigTmp/err" )" "1 1"
rigAssert "and no task and no call of ssh came of it" "$( rigTasks ) $( awk 'END { print NR }' "$rigTmp/ssh.calls" )" "0 0"
rm -f -- "$rigHome/.ssh/client.key"
rigRun --manager-deploy-start "$rigProject" steps "$rigShown"
rigAssert "a host whose ssh key is missing is refused before anything starts" "$rigRc $( grep -c 'no ssh key was found' "$rigTmp/err" )" "1 1"
: > "$rigHome/.ssh/client.key"

echo "-- 2. the plan that was shown is started, and reaches each host --"
rigRun --manager-deploy-start "$rigProject" steps "$rigShown"
rigTask="$( awk -F'\t' '$1 == "deploy-task" { print $2 ; }' "$rigTmp/out" )"
rigAssert "the start answers with its task, in one line" "$rigRc ${rigTask%%-*} $(( $( wc -l < "$rigTmp/out" ) ))" "0 action 1"
rigEnded "$rigTask"
rigAssert "it ran on the line deploy, and is done" "$( rigFact line ) $( rigFact state )" "deploy done"
rigAssert "the record says of which project, by whom and how" "$( rigFact projects ) $( rigFact by ) $( rigFact action ) $( rigFact trigger )" "['$rigProject'] $( id -un ) deploy-steps console"
rigAssert "each host was called once for the deploy, by its name and port, and once after it with nothing to run there" "$( grep -v ' true$' "$rigTmp/ssh.calls" | grep -c 'one.example.*2222' ) $( grep -v ' true$' "$rigTmp/ssh.calls" | grep -c 'two.example' ) $( sed 1,2d "$rigTmp/ssh.calls" | grep -c ' true$' )" "1 1 2"
rigRun --manager-deploy-target-list
rigAssert "and what each answered after the deploy is kept" "$( awk -F'\t' '$1 == "host-check" { print $2, $3, ( $5 == $4 ) ; }' "$rigTmp/out" | tr '\n' ',' )" "one.example:2222 reached 1,two.example:22 reached 1,"
rigAssert "with the script of its install steps" "$( grep -c 'bash ./exec' "$rigTmp/ssh.given" ) $( grep -c 'syncing files' "$rigTmp/ssh.given" )" "2 0"
rigRun --manager-deploy-project-read "$rigProject"
rigAssert "after a deploy from here its plan is the one that was deployed" \
	"$( awk -F'\t' '$1 == "deploy-compare" { print $2 ; }' "$rigTmp/out" )" "same"
printf 'echo changed\n' > "$rigWs/source/$rigProject/host/install/app.1.txt"
printf 'echo fresh\n' > "$rigWs/source/$rigProject/fresh.txt"
rm -f -- "$rigWs/source/$rigProject/removed.txt"
rigRun --manager-deploy-project-read "$rigProject"
rigAssert "a change in a source file since the last deploy is named, with its state" \
	"$( awk -F'\t' '$1 == "deploy-compare" { print $2 ; }' "$rigTmp/out" | LC_ALL=C sed -n 1p ) / $( awk -F'\t' '$1 == "deploy-file" { print $2, $3 ; }' "$rigTmp/out" | LC_ALL=C sort | LC_ALL=C tr '\n' ',' )" \
	"changed / added fresh.txt,changed host/install/app.1.txt,removed removed.txt,"
rigAssert "the changed source files are named as not ingested" \
	"$( awk -F'\t' '$1 == "deploy-not-ingested" && ($2 == "fresh.txt" || $2 == "host/install/app.1.txt") { print $2 ; }' "$rigTmp/out" | LC_ALL=C sort | LC_ALL=C tr '\n' ',' )" \
	"fresh.txt,host/install/app.1.txt,"

echo "-- 2a. what is not committed --"
rigCommitRows(){ ## the rows of the read on what is not committed, in one line
	rigRun --manager-deploy-project-read "$rigProject"
	awk -F'\t' '$1 == "deploy-commit" { print $2 ; } $1 == "deploy-uncommitted" { print $2, $3 ; }' "$rigTmp/out" | LC_ALL=C sort | tr '\n' ','
}
rigGit(){ HOME="$rigHome" git -C "$rigWs/source/rigrepo" -c user.name=rig -c user.email=rig@example.org "$@" > /dev/null 2>&1 || rigRefuse "git $1 failed in the rig" ; }
rigAssert "a project in no git checkout says so" "$( rigCommitRows )" "none,"
rigGit init
rigGit add -A
rigGit commit -m rig
rigAssert "a project with everything committed says so" "$( rigCommitRows )" "same,"
printf 'echo again\n' >> "$rigWs/source/$rigProject/host/install/app.1.txt"
mkdir -p "$rigWs/source/$rigProject/data" && printf 'new\n' > "$rigWs/source/$rigProject/data/two words.txt"
printf 'new\n' > "$rigWs/source/$rigProject/data/имя.txt"
printf 'staged\n' > "$rigWs/source/$rigProject/staged.txt"
rigGit add bb-app/staged.txt
mv "$rigWs/source/$rigProject/fresh.txt" "$rigTmp/fresh.kept"
printf 'elsewhere\n' > "$rigWs/source/rigrepo/cc-plain/other.txt"
rigAssert "each file that differs from the last commit is named with its state, by its path in the project, and none of another project" \
	"$( rigCommitRows )" "added data/two words.txt,added data/имя.txt,added staged.txt,changed,changed host/install/app.1.txt,removed fresh.txt,"
mv "$rigTmp/fresh.kept" "$rigWs/source/$rigProject/fresh.txt"

echo "-- 3. a host that did not take it --"
echo two.example > "$rigTmp/down"
rigRun --manager-deploy-start "$rigProject" steps "$( rigPlan "$rigProject" )"
rigEnded "$( awk -F'\t' '$1 == "deploy-task" { print $2 ; }' "$rigTmp/out" )"
rigAssert "a deploy that one host refused ends as failed, and the other host was served" "$( rigFact state ) $( grep -v ' true$' "$rigTmp/ssh.calls" | grep -c 'one.example' ) $( grep -v ' true$' "$rigTmp/ssh.calls" | grep -c 'two.example' )" "failed 2 2"
rigRun --manager-deploy-target-list
rigAssert "and the host that gives no answer after it is known as silent at once" "$( awk -F'\t' '$1 == "host-check" { print $2, $3 ; }' "$rigTmp/out" | tr '\n' ',' )" "one.example:2222 reached,two.example:22 unknown,"
( cd "$rigWs" && MMDAPP="$rigWs" python3 -B "$MDLT_ORIGIN/myx/myx.distro-source/sh-lib/runner/SourceRunner.py" --task-output "$( awk -F'"' '$2 == "id" { print $4 ; }' "$rigTmp/task" )" -65536 ) > "$rigTmp/said" 2>&1
rigAssert "the output says so too" "$( grep -c 'after the deploy one.example:2222 answers by ssh' "$rigTmp/said" ) $( grep -c 'after the deploy two.example:22 gives no answer by ssh' "$rigTmp/said" )" "1 1"

echo "-- 4. the last deploys, in the read of the project and in the list --"
rigLast="$( awk -F'"' '$2 == "id" { print $4 ; }' "$rigTmp/task" )"
## a task of another line that names the project is no deploy of it
( cd "$rigWs" && MMDAPP="$rigWs" python3 -B "$MDLT_ORIGIN/myx/myx.distro-source/sh-lib/runner/SourceRunner.py" --line-set build queue && MMDAPP="$rigWs" python3 -B "$MDLT_ORIGIN/myx/myx.distro-source/sh-lib/runner/SourceRunner.py" --task-put build --fact project="$rigProject" -- /usr/bin/true ) > "$rigTmp/build" 2>&1 < /dev/null || rigRefuse "the task of another line could not be put: $( tail -1 "$rigTmp/build" )"
rigRun --manager-deploy-project-read "$rigProject"
rigAssert "the read names each deploy with its task, way, end and person, the newest first" "$( awk -F'\t' '$1 == "deploy-run" { print $2, $3, $4, $6 ; }' "$rigTmp/out" )" "$rigLast steps failed $( id -un )"$'\n'"$rigTask steps done $( id -un )"
rigAssert "each with the moment it ended" "$( awk -F'\t' -v nowEpoch="$( date +%s )" '$1 == "deploy-run" { print ( $5 <= nowEpoch && $5 > nowEpoch - 600 ? "now" : $5 ) ; }' "$rigTmp/out" | tr '\n' ' ' )" "now now "
rigFaults(){ ## what a deploy wrote -- the rows of why it failed
	OUTPUT_TEXT="$1" python3 -c 'import json, os ; print(json.dumps({"text": os.environ["OUTPUT_TEXT"]}))' \
		| DEPLOY_ROWS=$'deploy-host\tone.example:2222\ndeploy-host\ttwo.example:22' python3 -B "$MDLT_ORIGIN/myx/myx.distro-.local/sh-lib/manager/LocalManagerDeployFaults.py"
}
rigAssert "the read says at which host the last deploy failed, and why, in the words of the deploy" "$( grep '^deploy-fault' "$rigTmp/out" )" $'deploy-fault\ttwo.example:22\t\tno way to two.example'
rigAssert "a step that failed is named, with the last error it told, and what follows it changes nothing" \
	"$( rigFaults $'using ssh, options: root@one.example -p 2222\n>>> script start: host/a.txt\n⛔ ERROR: an old trouble\n>>> script end: host/a.txt\n>>> script start: host/b.txt\nreading\n⛔ ERROR: no\tdisk\nlast words\n>>> script end: host/b.txt\n⛔ ERROR: deploy fragment failed: host/b.txt\nImageDeploy: ⛔ ERROR: the exec script failed (exit 1), the deploy is not finished\nDeploy: ⛔ ERROR: deploy failed, options: root@one.example -p 2222\nusing ssh, options: root@two.example -p 22\nfine' )" \
	$'deploy-fault\tone.example:2222\thost/b.txt\tno disk'
rigAssert "a deploy that failed before it reached a host says why alone" "$( rigFaults $'making it\nDeploy: ⛔ ERROR: no installer script found' )" $'deploy-fault\t\t\tno installer script found'
rigRun --manager-deploy-target-list
rigAssert "the list names the last one of the project, once" "$rigRc $( awk -F'\t' '$1 == "deploy-last" { print $2, $3, $4, $6 ; }' "$rigTmp/out" )" "0 $rigProject steps failed $( id -un )"

echo "-- 5. what changed since it was shown --"
echo nowhere.example > "$rigTmp/down"
rigDistroProject "$rigWs" rigrepo bb-app "$rigBody"'	image-install:exec-update-after:host/install/app.1.txt \
'
rigAssert "a change in the source that is not ingested is in no plan, as no deploy would take it" "$( rigPlan "$rigProject" )" "$rigShown"
rigDistroProject "$rigWs" rigrepo ee-late 'Provides: \
	deploy-ssh-target:three.example:22 \
'
( cd "$rigWs" && env -i MDAT_WORKSPACE_MODE=team-rig HOME="$rigHome" PATH="$MDLT_ORIGIN/myx/myx.distro-source/sh-scripts:$MDLT_ORIGIN/myx/myx.distro-system/sh-scripts:$rigPath" MMDAPP="$rigWs" MDLT_ORIGIN="$MDLT_ORIGIN" MDLT_OPTION="--run-from-path $MDLT_ORIGIN" \
	bash "$MDLT_ORIGIN/myx/myx.distro-source/sh-scripts/DistroSourcePrepare.fn.sh" --ingest-distro-index-from-source ) > "$rigTmp/ingest" 2>&1 < /dev/null || rigRefuse "the ingest failed: $( tail -3 "$rigTmp/ingest" )"
rigAssert "one more step is another plan" "$( [ "$( rigPlan "$rigProject" )" = "$rigShown" ] && echo same || echo other )" other
rigRun --manager-deploy-project-read "$rigProject"
rigAssert "the change since the last deploy names the step that was added" \
	"$( awk -F'\t' '$1 == "deploy-compare" { print $2 ; } $1 == "deploy-change" && $2 == "added" && $3 == "step" { print $4 ; }' "$rigTmp/out" )" \
	"changed"$'\n'"step host/install/app.1.txt (from rigrepo/bb-app)"
rigRun --manager-deploy-start "$rigProject" steps "$rigShown"
rigAssert "the plan shown before it is refused" "$rigRc $( grep -c 'is not the one that was shown' "$rigTmp/err" )" "1 1"

echo "-- 6. once the source is ingested, a deploy goes by what was ingested, and so do the plan and the list --"
rigShown="$( rigPlan "$rigProject" )"
rigDistroProject "$rigWs" rigrepo bb-app "$rigBody"
rigDistroProject "$rigWs" rigrepo ee-late 'Provides: \
	deploy-ssh-target:four.example:22 \
'
## the index of the source is made anew by whatever asks for it next, and the deploy does not read that one
rm -f "$rigWs"/.local/system-index/*
rigAssert "the plan is that of what was ingested, not of the newer source" "$( rigPlan "$rigProject" )" "$rigShown"
rigRun --manager-deploy-target-list
rigAssert "the list names the host that was ingested" "$rigRc $( grep -c '^deploy-target	rigrepo/ee-late	three.example' "$rigTmp/out" ) $( grep -c 'four.example' "$rigTmp/out" )" "0 1 0"
rigRun --manager-deploy-start "$rigProject" steps "$rigShown"
rigEnded "$( awk -F'\t' '$1 == "deploy-task" { print $2 ; }' "$rigTmp/out" )"
rigAssert "and that plan is started and done" "$rigRc $( rigFact state )" "0 done"
( cd "$rigWs" && env -i MDAT_WORKSPACE_MODE=team-rig HOME="$rigHome" PATH="$MDLT_ORIGIN/myx/myx.distro-source/sh-scripts:$MDLT_ORIGIN/myx/myx.distro-system/sh-scripts:$rigPath" MMDAPP="$rigWs" MDLT_ORIGIN="$MDLT_ORIGIN" MDLT_OPTION="--run-from-path $MDLT_ORIGIN" \
	bash "$MDLT_ORIGIN/myx/myx.distro-source/sh-scripts/DistroSourcePrepare.fn.sh" --ingest-distro-index-from-source ) > "$rigTmp/ingest" 2>&1 < /dev/null || rigRefuse "the second ingest failed: $( tail -3 "$rigTmp/ingest" )"
rigRun --manager-deploy-project-read "$rigProject"
rigAssert "the change since the last deploy names the step that was removed" \
	"$( awk -F'\t' '$1 == "deploy-compare" { print $2 ; } $1 == "deploy-change" && $2 == "removed" && $3 == "step" { print $4 ; }' "$rigTmp/out" )" \
	"changed"$'\n'"step host/install/app.1.txt (from rigrepo/bb-app)"

echo "-- 7. a check now reaches a host, or says unknown where it cannot --"
rigRun --manager-deploy-host-check one.example:2222
rigAssert "the check reaches a host that answers its ssh" \
	"$rigRc $( awk -F'\t' '$1 == "host-check" { print $1, $2, $3 ; }' "$rigTmp/out" )" \
	"0 host-check one.example:2222 reached"
rigReached="$( awk -F'\t' '$1 == "host-check" { print $4 ; }' "$rigTmp/out" )"
rigAssert "it says when the host last answered, which is now" "$( awk -F'\t' '$1 == "host-check" { print ( $4 != "" && $5 == $4 ) ; }' "$rigTmp/out" )" 1
echo one.example > "$rigTmp/down"
rigRun --manager-deploy-host-check one.example:2222
rigAssert "a host that does not answer is unknown, never well" \
	"$rigRc $( awk -F'\t' '$1 == "host-check" { print $1, $2, $3 ; }' "$rigTmp/out" )" \
	"0 host-check one.example:2222 unknown"

rigRun --manager-deploy-target-list
rigAssert "the list keeps the last check of a host, and when it last answered" \
	"$rigRc $( awk -F'\t' '$1 == "host-check" && $2 == "one.example:2222" { print $2, $3, ( $4 > 0 ), $5 ; }' "$rigTmp/out" )" \
	"0 one.example:2222 unknown 1 $rigReached"
: > "$rigTmp/ssh.calls"
rigRun --manager-deploy-host-check two.example:22 none.example:22 one.example:2222
rigAssert "several hosts are asked in one call, each once, and one that no project names is refused" "$rigRc $( awk -F'\t' '$1 == "host-check" { print $2, $3 ; }' "$rigTmp/out" | sort | tr '\n' ',' ) $( awk 'END { print NR }' "$rigTmp/ssh.calls" ) $( grep -c 'no deploy host of that name: none.example:22' "$rigTmp/err" )" "1 one.example:2222 unknown,two.example:22 reached, 2 1"

echo "-- 8. the help pair names it --"
rigHelp="$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/help/Help.DistroAgentsTools"
rigAssert "the syntax is echoed and documented once each" \
	"$( grep -c -x -F -e 'echo "📘 syntax: DistroAgentsTools.fn.sh --manager-deploy-start <project> files|steps|full <plan>" >&2' "$rigHelp.exec.include" ) $( grep -c -x -F -e '📘 syntax: DistroAgentsTools.fn.sh --manager-deploy-start <project> files|steps|full <plan>' "$rigHelp.help.md" )" "1 1"

if [ "$rigFails" -ne 0 ] ; then
	echo "⛔ MANAGER DEPLOY START CHECK FAILED: $rigFails of $(( rigPasses + rigFails ))" >&2
	exit 1
fi
printf 'MANAGER_DEPLOY_START: OK (%d assertions, offline)\n' "$rigPasses"
