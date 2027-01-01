#!/usr/bin/env bash
## Behavioural check on --manager-deploy-setting-set, which gives one setting of a project a new value in the project.inf of that project, and on the rows of --manager-deploy-project-read that a form of it stands on.
## Held: an own line takes the value where it stands, one that a required project sets gets an own line, and nothing else of the file changes. A list, a setting taken from a file, a value that the file cannot carry,
## and a file that is another than the person saw are refused, with the file as it was. No answer holds a value.
## Offline: a workspace built here, and no host.
[ -z "${LC_ALL:-}" ] || { LANG="$LC_ALL" ; export LANG ; unset LC_ALL ; } ; LC_COLLATE=C ; export LC_COLLATE
set -u
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set}"
rigDeployTool="$MDLT_ORIGIN/myx/myx.distro-deploy/sh-scripts/DistroDeployTools.fn.sh"
rigRefuse(){ echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1 ; }
[ -f "$rigDeployTool" ] || rigRefuse "the deploy tool is not at the origin this workspace resolves: $rigDeployTool"
. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/rig-distro-workspace.include.sh" || exit 1
rigTmp="$( rigDistroTmp AgentsManagerDeploySettingSetCheck )" || exit 1
trap 'rm -rf -- "$rigTmp"' EXIT
rigWs="$rigTmp/ws" ; rigHome="$rigTmp/home"
mkdir -p "$rigHome"
rigDistroWorkspace "$rigWs" rigrepo || rigRefuse "the rig workspace could not be made"
rigDistroProject "$rigWs" rigrepo aa-base 'Provides: \
	image-install:context-variable:RIG_PORT:define:8080 \
	image-install:context-variable:RIG_LANG:create:en \
	image-install:context-variable:RIG_WORDS:insert:base \
'
rigDistroProject "$rigWs" rigrepo bb-host 'Requires: \
	aa-base \

Provides: \
	deploy-ssh-target:rig.example:2222 \
	image-install:context-variable:RIG_NAME:define:old-kept-word \
	image-install:context-variable:RIG_WORDS:insert:own \
	image-install:context-variable:RIG_SECRET:import:.:secrets/rig.txt \
'
rigDistroProject "$rigWs" rigrepo cc-bare 'Requires: \
	aa-base \

Provides: \
	deploy-ssh-target:bare.example:2222 \
'
rigFile="$rigWs/source/rigrepo/bb-host/project.inf"
chmod 640 "$rigFile"
cp -p "$rigFile" "$rigTmp/first.inf"

rigPasses=0 rigFails=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then
		printf '  PASS  %s\n' "$1" ; rigPasses=$(( rigPasses + 1 ))
	else
		printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFails=$(( rigFails + 1 ))
	fi
}
rigRun(){ ## the text of the standard input, words... -- the deploy console’s call from the rig workspace; rc in rigRc, stdout in out, stderr in err
	local runPath
	runPath="$( rigDistroPath )" || rigRefuse "no myx.common on PATH, which the source scan needs"
	rigRc=0
	( cd "$rigWs" && env -i MDAT_WORKSPACE_MODE=team-rig HOME="$rigHome" PATH="$runPath" MMDAPP="$rigWs" MDLT_ORIGIN="$MDLT_ORIGIN" MDLT_OPTION="--run-from-path $MDLT_ORIGIN" \
		bash "$rigDeployTool" "${@:2}" ) > "$rigTmp/out" 2> "$rigTmp/err" <<< "$1" || rigRc=$?
}
rigDigest(){ ## project -- the digest that the read gives of its file
	rigRun "" --manager-deploy-project-read "rigrepo/$1"
	awk -F'\t' '$1 == "deploy-setting-file" { print $2 ; }' "$rigTmp/out"
}
rigRefused(){ ## what is asserted, its words, the text of the standard input, words...
	cp -p "$rigFile" "$rigTmp/before.inf"
	rigRun "$3" --manager-deploy-setting-set "${@:4}"
	rigAssert "$1 is refused, and the file stays" "$rigRc/$( wc -c < "$rigTmp/out" | tr -d ' ' )/$( grep -c -F -- "$2" "$rigTmp/err" )/$( cmp -s "$rigFile" "$rigTmp/before.inf" && echo same )" "1/0/1/same"
}

echo "-- 1. what the read says of the settings --"
rigSeen="$( rigDigest bb-host )"
rigAssert "it names the settings that hold one value and stand in no file" "$( awk -F'\t' '$1 == "deploy-setting-free" { print $2 ; }' "$rigTmp/out" | sort | tr '\n' ' ' )" "RIG_LANG RIG_NAME RIG_PORT "
rigAssert "it gives the digest of the file" "$rigSeen" "$( cksum < "$rigFile" | sed 's/ /-/' )"
rigAssert "it shows no value" "$( grep -c -e old-kept-word -e 8080 "$rigTmp/out" )" 0

echo "-- 2. an own setting --"
rigRun 'https://rig.example:8443/a?b=1&c' --manager-deploy-setting-set rigrepo/bb-host RIG_NAME "$rigSeen"
rigAssert "its line takes the value where it stands, and nothing else changes" "$rigRc/$( diff "$rigTmp/first.inf" "$rigFile" | sed -n '/^[<>]/p' )" "0/$( printf '%s\n' '<	image-install:context-variable:RIG_NAME:define:old-kept-word \' '>	image-install:context-variable:RIG_NAME:define:https://rig.example:8443/a?b=1&c \' | sed 's/^\(.\)/\1 /' )"
rigAssert "the answer names the setting and the file as it is now, and no value" "$( < "$rigTmp/out" )" "deploy-setting-set"$'\t'"RIG_NAME"$'\t'"$( cksum < "$rigFile" | sed 's/ /-/' )"
rigAssert "the file keeps its mode" "$( ls -l "$rigFile" | cut -c1-10 )" "-rw-r-----"
rigAssert "nothing is left beside it" "$( ls -A "$rigWs/source/rigrepo/bb-host" )" "project.inf"
rigSeen="$( rigDigest bb-host )"
rigAssert "the project is then one with source that is not ingested" "$( awk -F'\t' '$1 == "deploy-not-ingested" { print $2 ; }' "$rigTmp/out" )" "project.inf"

echo "-- 3. a setting of a required project --"
rigRun 9090 --manager-deploy-setting-set rigrepo/bb-host RIG_PORT "$rigSeen"
rigAssert "the project gets a line of its own, among its settings" "$rigRc/$( grep -c -x -F -- '	image-install:context-variable:RIG_PORT:define:9090 \' "$rigFile" )/$( grep -c '' "$rigFile" )" "0/1/$(( $( grep -c '' "$rigTmp/first.inf" ) + 1 ))"
rigAssert "the required project stays as it is" "$( grep -c 'RIG_PORT:define:8080' "$rigWs/source/rigrepo/aa-base/project.inf" )" 1
rigTools=( env -i HOME="$rigHome" PATH="$( rigDistroPath ):$MDLT_ORIGIN/myx/myx.distro-deploy/sh-scripts:$MDLT_ORIGIN/myx/myx.distro-source/sh-scripts:$MDLT_ORIGIN/myx/myx.distro-system/sh-scripts" MMDAPP="$rigWs" MDLT_ORIGIN="$MDLT_ORIGIN" MDLT_OPTION="--run-from-path $MDLT_ORIGIN" )
( cd "$rigWs" && "${rigTools[@]}" bash "$MDLT_ORIGIN/myx/myx.distro-source/sh-scripts/DistroSourcePrepare.fn.sh" --ingest-distro-index-from-source ) > "$rigTmp/ingest.out" 2>&1 < /dev/null || rigRefuse "the rig source could not be ingested: $( tail -3 "$rigTmp/ingest.out" )"
rigAssert "after an ingest a deploy sends both values" "$( cd "$rigWs" && "${rigTools[@]}" bash "$MDLT_ORIGIN/myx/myx.distro-deploy/sh-scripts/DeployProjectSsh.fn.sh" --project rigrepo/bb-host --print-context-variables 2> /dev/null < /dev/null | grep -c -x -F -e 'RIG_PORT=9090' -e 'RIG_NAME=https://rig.example:8443/a\?b=1\&c' )" 2
rigRun it --manager-deploy-setting-set rigrepo/cc-bare RIG_LANG "$( rigDigest cc-bare )"
rigAssert "a project with no setting yet gets its first one" "$rigRc/$( sed -n '/^Provides:/{n;p;}' "$rigWs/source/rigrepo/cc-bare/project.inf" )" '0/	image-install:context-variable:RIG_LANG:define:it \'

echo "-- 4. what it refuses --"
rigSeen="$( rigDigest bb-host )"
rigRefused "a list" "holds several values or comes from a file" new rigrepo/bb-host RIG_WORDS "$rigSeen"
rigRefused "a setting taken from a file" "holds several values or comes from a file" new rigrepo/bb-host RIG_SECRET "$rigSeen"
rigRefused "one that the project does not know" "has no setting RIG_NONE" new rigrepo/bb-host RIG_NONE "$rigSeen"
rigRefused "a value with a blank" "cannot stand in a project.inf" "two words" rigrepo/bb-host RIG_NAME "$rigSeen"
rigRefused "a value with a backslash" "cannot stand in a project.inf" 'a\b' rigrepo/bb-host RIG_NAME "$rigSeen"
rigRefused "a value of two lines" "cannot stand in a project.inf" $'a\nb' rigrepo/bb-host RIG_NAME "$rigSeen"
rigRefused "no value" "no value was given" "" rigrepo/bb-host RIG_NAME "$rigSeen"
rigRefused "a file that is another than the person saw" "is not the one that was shown" new rigrepo/bb-host RIG_NAME 1-1
rigRefused "a project that is none" "no source project of that name" new rigrepo/zz-none RIG_NAME "$rigSeen"
rigRefused "a missing word" "syntax is --manager-deploy-setting-set" new rigrepo/bb-host RIG_NAME
rigAssert "a refused value is not repeated" "$( rigRun 'two words' --manager-deploy-setting-set rigrepo/bb-host RIG_NAME "$rigSeen" ; grep -c 'two words' "$rigTmp/err" )" 0

echo "-- the help pair names it --"
rigAssert "the syntax is echoed and documented once each" "$( grep -c -x -F -e 'echo "📘 syntax: DistroAgentsTools.fn.sh --manager-deploy-setting-set <project> <setting> <file digest>" >&2' "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/help/Help.DistroAgentsTools.exec.include" ) $( grep -c -x -F -e '📘 syntax: DistroAgentsTools.fn.sh --manager-deploy-setting-set <project> <setting> <file digest>' "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/help/Help.DistroAgentsTools.help.md" )" "1 1"

if [ "$rigFails" -ne 0 ] ; then
	echo "⛔ MANAGER DEPLOY SETTING SET CHECK FAILED: $rigFails of $(( rigPasses + rigFails ))" >&2
	exit 1
fi
printf 'MANAGER_DEPLOY_SETTING_SET: OK (%d assertions, offline)\n' "$rigPasses"
