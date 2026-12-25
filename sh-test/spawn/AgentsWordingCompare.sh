#!/usr/bin/env bash
## AgentsWordingCompare.sh -- which wording of the team's rules makes models work better on tasks given over several messages.
##
##   AgentsWordingCompare.sh --arm <name>=<team-text-file> --arm <name>=<team-text-file> [--arm ...]
##
## The first arm is the baseline each other arm is compared with. An arm's file is the whole team text a model is given:
## two arms that differ in one passage measure that passage.
##
## An arm may also be a skillset folder, the one that holds magic-team/: its text is then what a member loads from it,
## magic-team.basic.md and magic-team.armed.md, merged by the tooling's own merge. A change is compared as
##   --arm before=<skillset folder> --arm after=<the folder with the change>
##   --team-member <name>  folder arms carry that member's own basic and armed files ahead of the team's
##   --case <name>      only the scenarios whose cases.txt names that case of magic-team/reference/cases.md, as often as
##                      wanted; the long scenario is run only where --scenario all4 asks for it
##   --preset <name>    a model, as often as wanted; default: mdv-deepseek-flash mdv-gpu001-qwen mdv-deepseek-pro
##   --set <set>        held-back (default: the four scenarios and the long one, all4) or open
##   --scenario <name>  only these of the set, as often as wanted
##   --runs <n>         runs of each arm on each scenario and preset; default 4
##   --lanes 1|2        calls at once on one preset; default 1. Another comparison running now counts against the same two.
##   --round-cap <n>    rounds a message may take before the run is marked capped; default 30
##   --retry-wait <s>   seconds before the one retry of a failed call; default 20
##   --out <folder>     a new folder; default $MMDAPP/.local/temp/wording/<time>
##   --call <script>    a stand-in for the model, as AgentsWordingRun.sh takes it
##   AgentsWordingCompare.sh --report <folder>   score and report a comparison again, without calling a model
##
## The folder keeps what was run: the arms, the scenarios and the harness as they were at the start, one folder a run,
## scores.tsv and report.txt. Whoever writes a wording reads report.txt and nothing under scenarios/ or runs/ of a
## held-back comparison.
## Exit: 0 every run ended as runs end; 3 some runs are marked capped, markup or errored; 1 a harness fault; 2 a refused call.
set -u
cmpHere="$( cd "${BASH_SOURCE%/*}" && pwd -P )"
cmpRefuse(){ echo "⛔ ERROR: AgentsWordingCompare: $1" >&2 ; exit 2 ; }

## ---- the report ----
cmpReport(){ ## comparison folder
	local dir="$1" preset scen arm run folder status mark row total=0 marked=0 fault=0
	[ -f "$dir/jobs.tsv" ] && [ -f "$dir/compare.meta" ] || cmpRefuse "not a comparison folder: $dir"
	: > "$dir/scores.tsv" ; : > "$dir/checks.tsv" ; : > "$dir/notes.tsv"
	while IFS=$'\t' read -r preset scen arm run ; do
		total=$(( total + 1 ))
		folder="$dir/runs/$preset/$scen/$arm.$run"
		status="$( cat "$folder/status" 2> /dev/null )"
		case "$status" in
			done) mark="-" ; ! grep -q '^cut' "$folder/marks.tsv" || mark="cut" ;;
			capped) mark="capped" ;;
			markup) mark="markup" ;;
			*) mark="error" ;;
		esac
		## the replies are read again here, so a folder made before the runner knew the markup is marked too
		if [ "$mark" != error ] && LC_ALL=C awk -f "$cmpHere/AgentsWordingMarkup.awk" "$folder"/replies/*.md < /dev/null 2> /dev/null ; then mark="markup" ; fi
		[ "$mark" = "-" ] || { marked=$(( marked + 1 )) ; printf 'marked\t%s\t%s\t%s\t%s\n' "$preset" "$arm" "$mark" "$scen/$arm.$run" >> "$dir/notes.tsv" ; }
		if [ -d "$folder/world" ] ; then
			! grep -q '^no-end' "$folder/marks.tsv" || printf 'noend\t%s\t%s\t-\t%s\n' "$preset" "$arm" "$scen/$arm.$run" >> "$dir/notes.tsv"
			row="$( LC_ALL=C awk -v scenDir="$dir/scenarios/$scen" -v runDir="$folder" -f "$dir/harness/AgentsWordingMatch.awk" -f "$dir/harness/AgentsWordingScore.awk" "$dir/scenarios/$scen/checks.tsv" )" || {
				echo "⛔ ERROR: AgentsWordingCompare: the run could not be scored: $folder" >&2 ; fault=1 ; continue ; }
			[ "$mark" = capped ] || [ "$mark" = markup ] || [ "$mark" = error ] || printf '%s\n' "$row" | awk -F'\t' -v OFS='\t' -v presetWord="$preset" -v armWord="$arm" -v scenWord="$scen" '$1 != "TOTAL" { print presetWord, armWord, scenWord "/" $1, $3 ; }' >> "$dir/checks.tsv"
			row="$( printf '%s\n' "$row" | awk -F'\t' -v OFS='\t' '$1 == "TOTAL" { print $2, $3, $4, $5 ; }' )"
		else
			row="$( printf '0\t1\t0\t1' )"
		fi
		printf '%s\t%s\t%s\t%s\t%s\t%s\n' "$preset" "$scen" "$arm" "$run" "$mark" "$row" >> "$dir/scores.tsv"
	done < "$dir/jobs.tsv"

	{
		sed -n '/^[a-z]/p' "$dir/compare.meta"
		echo
		if [ "$marked" -gt 0 ] ; then
			echo "MARKED RUNS: $marked of $total. capped, markup and error are left out of the scores, cut is scored. The verdict lines below say what that weighs."
		else
			echo "MARKED RUNS: none of $total."
		fi
		echo
		LC_ALL=C awk -v armList="$( sed -n 's/^arm \([^ ]*\) .*/\1/p' "$dir/compare.meta" | tr '\n' ' ' )" -f "$dir/harness/AgentsWordingStats.awk" "$dir/scores.tsv" || fault=1
		echo
		echo "CHECKS FAILED, runs failing / runs scored:"
		awk -F'\t' '{ groupKey = $1 " " $2 ; runTotal[groupKey, $3]++ ; if ( !( groupKey in seenGroup ) ) { seenGroup[groupKey] = 1 ; groupOrder[++groupCount] = groupKey ; } if ( $4 == "fail" ) { if ( !failedCount[groupKey, $3] ) failedIds[groupKey] = failedIds[groupKey] " " $3 ; failedCount[groupKey, $3]++ ; } ; }
			END { for ( groupAt = 1 ; groupAt <= groupCount ; groupAt++ ) { groupKey = groupOrder[groupAt] ; idCount = split( failedIds[groupKey], idList, " " ) ; printf "  %s:", groupKey ; for ( idAt = 1 ; idAt <= idCount ; idAt++ ) printf " %s %d/%d", idList[idAt], failedCount[groupKey, idList[idAt]], runTotal[groupKey, idList[idAt]] ; printf "%s\n", ( idCount ? "" : " none" ) ; } ; }' "$dir/checks.tsv" || fault=1
		echo
		LC_ALL=C awk -v armList="$( sed -n 's/^arm \([^ ]*\) .*/\1/p' "$dir/compare.meta" | tr '\n' ' ' )" -f "$cmpHere/AgentsWordingGoals.awk" "$dir/checks.tsv" || fault=1
		if [ -s "$dir/notes.tsv" ] ; then
			echo
			echo "MARKED AND NOTED RUNS (noend: a file body had no END line; the run is scored):"
			awk -F'\t' '{ printf "  %s %s %s %s\n", ( $1 == "noend" ? "noend" : $4 ), $2, $3, $5 ; }' "$dir/notes.tsv" || fault=1
		fi
	} > "$dir/report.txt"
	cat "$dir/report.txt"
	[ "$fault" = 0 ] || return 1
	! grep -qE '	(capped|markup|error)	' "$dir/scores.tsv" || return 3
	return 0
}

if [ "${1:-}" = --report ] ; then
	[ -n "${2:-}" ] || cmpRefuse "--report takes a folder"
	cmpReport "$2" ; exit $?
fi

## ---- the comparison ----
cmpArms="" cmpArmFiles=() cmpMember="" cmpCases="" cmpPresets="" cmpSet=held-back cmpOnly="" cmpRuns=4 cmpLanes=1 cmpCap=30 cmpWait=20 cmpOut="" cmpCall=""
while [ $# -gt 0 ] ; do
	[ $# -ge 2 ] || cmpRefuse "no value for $1"
	case "$1" in
		--arm)
			case "$2" in *=*) ;; *) cmpRefuse "--arm takes <name>=<team-text-file>" ;; esac
			cmpName="${2%%=*}" ; cmpFile="${2#*=}"
			case "$cmpName" in ''|*[!A-Za-z0-9_-]*) cmpRefuse "an arm's name is letters, digits, - and _ : $cmpName" ;; esac
			case " $cmpArms " in *" $cmpName "*) cmpRefuse "two arms are named $cmpName" ;; esac
			if [ -d "$cmpFile" ] ; then
				[ -s "$cmpFile/magic-team/magic-team.basic.md" ] && [ -s "$cmpFile/magic-team/magic-team.armed.md" ] || cmpRefuse "not a skillset folder, it holds no magic-team/ text: $cmpFile"
			else
				[ -s "$cmpFile" ] || cmpRefuse "no team text: $cmpFile"
			fi
			cmpArms="${cmpArms:+$cmpArms }$cmpName" ; cmpArmFiles+=( "$cmpFile" )
		;;
		--preset) case "$2" in ''|*[!A-Za-z0-9_.-]*) cmpRefuse "not a preset name: $2" ;; esac ; cmpPresets="${cmpPresets:+$cmpPresets }$2" ;;
		--set) cmpSet="$2" ;;
		--team-member) case "$2" in ''|*[!A-Za-z0-9_-]*) cmpRefuse "not a member name: $2" ;; esac ; cmpMember="$2" ;;
		--case) case "$2" in ''|*[!A-Za-z0-9_-]*) cmpRefuse "not a case name: $2" ;; esac ; cmpCases="${cmpCases:+$cmpCases }$2" ;;
		--scenario) cmpOnly="${cmpOnly:+$cmpOnly }$2" ;;
		--runs) cmpRuns="$2" ;;
		--lanes) cmpLanes="$2" ;;
		--round-cap) cmpCap="$2" ;;
		--retry-wait) cmpWait="$2" ;;
		--out) cmpOut="$2" ;;
		--call) cmpCall="$2" ;;
		*) cmpRefuse "unknown argument: $1" ;;
	esac
	shift 2
done
[ "$( echo $cmpArms | wc -w )" -ge 2 ] || cmpRefuse "two or more --arm, the first being the baseline"
[ -n "$cmpPresets" ] || cmpPresets="mdv-deepseek-flash mdv-gpu001-qwen mdv-deepseek-pro"
case "$cmpSet" in held-back|open) ;; *) cmpRefuse "--set is held-back or open" ;; esac
case "$cmpRuns" in ''|*[!0-9]*|0) cmpRefuse "--runs is a number above zero" ;; esac
case "$cmpLanes" in 1|2) ;; *) cmpRefuse "--lanes is 1 or 2: a preset takes at most two calls at a time" ;; esac
[ -z "$cmpCall" ] || [ -f "$cmpCall" ] || cmpRefuse "no such stand-in: $cmpCall"
if [ -z "$cmpOut" ] ; then
	[ -n "${MMDAPP:-}" ] || cmpRefuse "MMDAPP is not set, so give --out"
	cmpOut="$MMDAPP/.local/temp/wording/$( date -u +%Y%m%dT%H%M%SZ )-$$"
fi
[ ! -e "$cmpOut" ] || cmpRefuse "the folder is there already: $cmpOut"

cmpAll=""
for cmpDir in "$cmpHere/$cmpSet"/*/ ; do
	[ -f "$cmpDir/checks.tsv" ] && cmpAll="${cmpAll}${cmpDir%/}"$'\n'
done
for cmpMd in "$cmpHere/$cmpSet"/*.md ; do
	[ -f "$cmpMd" ] || continue
	cmpStem="${cmpMd##*/}" ; cmpStem="${cmpStem%.md}"
	cmpLine="" ; IFS= read -r cmpLine < "$cmpMd" || :
	[ "$cmpLine" = "# $cmpStem" ] || continue
	cmpAll="${cmpAll}${cmpStem}"$'\n'
done
cmpAll="$( printf '%s' "$cmpAll" | awk -F/ 'NF { nameText = $NF ; if ( !( nameText in seenName ) ) { seenName[nameText] = 1 ; outList = outList ( outList == "" ? "" : " " ) nameText ; } ; } END { printf "%s", outList ; }' )"
[ "$cmpSet" != held-back ] || cmpAll="$cmpAll all4"

## everything a run reads is copied first and read from the copy, so nothing edited meanwhile reaches one arm and not another
mkdir -p "$cmpOut/harness" "$cmpOut/arms" "$cmpOut/scenarios" "$cmpOut/runs" || cmpRefuse "cannot make $cmpOut"
cmpOut="$( cd "$cmpOut" && pwd -P )"
trap 'rm -rf -- "$cmpOut" ; :' EXIT
cp "$cmpHere"/AgentsWording*.awk "$cmpHere"/AgentsWordingRun.sh "$cmpHere"/AgentsWordingLoad.sh "$cmpHere"/AgentsWordingMerge.sh "$cmpHere"/intro.md "$cmpOut/harness/" || cmpRefuse "cannot keep the harness"
## an md scenario has cases.txt only in its expansion, so the md scenarios are expanded before a case is looked up
if [ -n "$cmpOnly" ] && [ -z "$cmpCases" ] ; then cmpMdNames="$cmpOnly" ; else cmpMdNames="$cmpAll" ; fi
for cmpName in $cmpMdNames ; do
	[ -f "$cmpHere/$cmpSet/$cmpName.md" ] || continue
	cmpLoaded="$( bash "$cmpOut/harness/AgentsWordingLoad.sh" "$cmpHere/$cmpSet/$cmpName" "$cmpOut/scenarios/$cmpName.load" )" || cmpRefuse "cannot expand the scenario $cmpName"
	mv "$cmpLoaded" "$cmpOut/scenarios/$cmpName" && rmdir "$cmpOut/scenarios/$cmpName.load" || cmpRefuse "cannot expand the scenario $cmpName"
done
cmpScenarios="" cmpCaseLines=""
if [ -z "$cmpOnly$cmpCases" ] ; then cmpScenarios="$cmpAll" ; else
	for cmpName in $cmpOnly ; do
		case " $cmpAll " in *" $cmpName "*) ;; *) cmpRefuse "no scenario $cmpName in the set $cmpSet: $cmpAll" ;; esac
		cmpScenarios="${cmpScenarios:+$cmpScenarios }$cmpName"
	done
	for cmpCase in $cmpCases ; do
		cmpOf=""
		for cmpName in $cmpAll ; do
			[ -f "$cmpHere/$cmpSet/$cmpName.md" ] && cmpCasesFile="$cmpOut/scenarios/$cmpName/cases.txt" || cmpCasesFile="$cmpHere/$cmpSet/$cmpName/cases.txt"
			[ -f "$cmpCasesFile" ] && grep -qxF -- "$cmpCase" "$cmpCasesFile" || continue
			cmpOf="${cmpOf:+$cmpOf }$cmpName"
			case " $cmpScenarios " in *" $cmpName "*) ;; *) cmpScenarios="${cmpScenarios:+$cmpScenarios }$cmpName" ;; esac
		done
		[ -n "$cmpOf" ] || cmpRefuse "no scenario of the set $cmpSet names the case $cmpCase"
		cmpCaseLines="${cmpCaseLines}case $cmpCase: $cmpOf"$'\n'
	done
fi
for cmpName in $cmpMdNames ; do
	[ -f "$cmpHere/$cmpSet/$cmpName.md" ] || continue
	case " $cmpScenarios " in *" $cmpName "*) ;; *) rm -rf -- "$cmpOut/scenarios/$cmpName" ;; esac
done

## a folder arm is merged as a member's load is: each file under its name, front matter gone, headings one lower
cmpMerge(){ ## skillset folder
	local dir="$1" mix=() file
	for file in ${cmpMember:+"$cmpMember/$cmpMember.basic.md" "$cmpMember/$cmpMember.armed.md"} magic-team/magic-team.basic.md magic-team/magic-team.armed.md ; do
		[ -s "$dir/$file" ] || return 1
		mix+=( --mixin "$dir/$file" "${file##*/}" )
	done
	bash "${MDLT_ORIGIN:?}/myx/myx.distro-agents/sh-scripts/DistroAgentsTools.fn.sh" --intern-merge-md-files --section-prefix 1 --section-limit 9 "${mix[@]}" < /dev/null
}
cmpI=0
for cmpName in $cmpArms ; do
	if [ -d "${cmpArmFiles[$cmpI]}" ] ; then
		cmpMerge "${cmpArmFiles[$cmpI]}" > "$cmpOut/arms/$cmpName.md" && [ -s "$cmpOut/arms/$cmpName.md" ] || cmpRefuse "cannot merge the arm $cmpName from ${cmpArmFiles[$cmpI]}"
	else
		cp "${cmpArmFiles[$cmpI]}" "$cmpOut/arms/$cmpName.md" || cmpRefuse "cannot keep the arm $cmpName"
	fi
	cmpI=$(( cmpI + 1 ))
done
for cmpName in $cmpScenarios ; do
	if [ "$cmpName" = all4 ] ; then
		bash "$cmpOut/harness/AgentsWordingMerge.sh" "$cmpOut/scenarios/all4" choir="$cmpHere/held-back/choir-concert" house="$cmpHere/held-back/house-move" pet="$cmpHere/held-back/pet-sitter" family="$cmpHere/held-back/family-weekend" || cmpRefuse "cannot build all4"
	elif [ ! -f "$cmpHere/$cmpSet/$cmpName.md" ] ; then
		mkdir -p "$cmpOut/scenarios/$cmpName" && cp -R "$cmpHere/$cmpSet/$cmpName/world" "$cmpHere/$cmpSet/$cmpName/turns.txt" "$cmpHere/$cmpSet/$cmpName/checks.tsv" "$cmpHere/$cmpSet/$cmpName/project.tsv" "$cmpHere/$cmpSet/$cmpName/refused.txt" "$cmpOut/scenarios/$cmpName/" || cmpRefuse "cannot keep the scenario $cmpName"
	fi
done

{
	printf 'started %s\n' "$( date -u +%Y-%m-%dT%H:%M:%SZ )"
	cmpI=0
	for cmpName in $cmpArms ; do
		printf 'arm %s %s (cksum %s)\n' "$cmpName" "${cmpArmFiles[$cmpI]}" "$( cksum < "$cmpOut/arms/$cmpName.md" | cut -d' ' -f1 )"
		cmpI=$(( cmpI + 1 ))
	done
	## two arms with one text measure nothing but chance: said, so it is never read as a finding about a change
	cmpSeen=""
	for cmpName in $cmpArms ; do
		for cmpOther in $cmpSeen ; do
			! cmp -s "$cmpOut/arms/$cmpOther.md" "$cmpOut/arms/$cmpName.md" || printf 'same text: %s %s -- any difference between them is chance\n' "$cmpOther" "$cmpName"
		done
		cmpSeen="${cmpSeen:+$cmpSeen }$cmpName"
	done
	[ -z "$cmpMember" ] || printf 'folder arms carry the member %s\n' "$cmpMember"
	printf '%s' "$cmpCaseLines"
	printf 'presets %s\n' "$cmpPresets"
	printf 'set %s: %s\n' "$cmpSet" "$cmpScenarios"
	printf 'runs %s  lanes %s  round-cap %s\n' "$cmpRuns" "$cmpLanes" "$cmpCap"
	printf 'model %s\n' "${cmpCall:+a stand-in, not a model: $cmpCall}${cmpCall:-plain agent, no tools}"
	printf 'harness cksum %s  scenarios cksum %s\n' "$( cd "$cmpOut/harness" && LC_ALL=C ls | xargs cat | cksum | cut -d' ' -f1 )" "$( cd "$cmpOut/scenarios" && find . -type f | LC_ALL=C sort | xargs cat | cksum | cut -d' ' -f1 )"
} > "$cmpOut/compare.meta"
trap - EXIT

## the runs, in the order each preset takes them: the arms side by side, and each in turn going first
awk -v presetList="$cmpPresets" -v scenarioList="$cmpScenarios" -v armList="$cmpArms" -v runCount="$cmpRuns" 'BEGIN {
	presetCount = split( presetList, presetWord, " " ) ; scenarioCount = split( scenarioList, scenarioWord, " " ) ; armCount = split( armList, armWord, " " )
	for ( presetAt = 1 ; presetAt <= presetCount ; presetAt++ ) for ( runAt = 1 ; runAt <= runCount ; runAt++ ) for ( scenarioAt = 1 ; scenarioAt <= scenarioCount ; scenarioAt++ ) for ( armAt = 0 ; armAt < armCount ; armAt++ )
		printf "%s\t%s\t%s\t%d\n", presetWord[presetAt], scenarioWord[scenarioAt], armWord[( armAt + runAt + scenarioAt ) % armCount + 1], runAt
}' > "$cmpOut/jobs.tsv"
echo "comparing: $( grep -c . "$cmpOut/jobs.tsv" ) runs, in $cmpOut"

cmpLane(){ ## preset, lane
	local preset scen arm run folder callArgs=()
	[ -z "$cmpCall" ] || callArgs=( --call "$cmpCall" )
	awk -F'\t' -v presetWord="$1" -v laneNumber="$2" -v laneCount="$cmpLanes" '$1 == presetWord { if ( jobAt++ % laneCount == laneNumber - 1 ) print ; }' "$cmpOut/jobs.tsv" | while IFS=$'\t' read -r preset scen arm run ; do
		folder="$cmpOut/runs/$preset/$scen/$arm.$run"
		mkdir -p "${folder%/*}"
		bash "$cmpOut/harness/AgentsWordingRun.sh" --scenario "$cmpOut/scenarios/$scen" --team "$cmpOut/arms/$arm.md" --preset "$preset" --out "$folder" \
			--round-cap "$cmpCap" --retry-wait "$cmpWait" ${callArgs[@]+"${callArgs[@]}"} < /dev/null > "$folder.log" 2>&1
		echo "run $preset $scen $arm.$run: $( cat "$folder/status" 2> /dev/null || echo "did not start, see $folder.log" )"
	done
}
for cmpName in $cmpPresets ; do
	cmpI=1
	while [ "$cmpI" -le "$cmpLanes" ] ; do cmpLane "$cmpName" "$cmpI" & cmpI=$(( cmpI + 1 )) ; done
done
wait
cmpReport "$cmpOut"
exit $?
