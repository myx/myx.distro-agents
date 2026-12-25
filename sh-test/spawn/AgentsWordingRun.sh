#!/usr/bin/env bash
## AgentsWordingRun.sh -- one run of one scenario with one team text on one preset. The model reads, writes, deletes and checks
## the files of a throwaway folder over the scenario's messages. Model text is parsed, never evaluated.
## The messages are turns.txt of the scenario, one a line, taken as written. An empty line is a fault, never a message.
##   AgentsWordingRun.sh --scenario <folder or .md> --team <file> --preset <name> --out <new folder>
##                       [--round-cap <n>] [--retry-wait <seconds>] [--call <script>]
## --scenario: a folder, or a scenario md expanded by AgentsWordingLoad.sh into <new folder>/scenario.
## --call: a script run as `bash <script> <preset> <prompt-file>` that prints the reply; left out, a plain agent with no tools.
## The run folder keeps: world/ (the files now), snap/<n>/ (the files before message n), asks.tsv, marks.tsv, history.md,
## replies/, status (done | capped | markup | errored). Exit 0 for done, capped or markup, 1 for errored, 2 for a call that
## cannot start. A reply holding a tool call in the model's own markup ends the run as markup (AgentsWordingMarkup.awk).
set -u
runHere="$( cd "${BASH_SOURCE%/*}" && pwd -P )"
runRefuse(){ echo "⛔ ERROR: AgentsWordingRun: $1" >&2 ; exit 2 ; }

runScen="" runTeam="" runPreset="" runOut="" runCap=30 runWait=20 runCall=""
while [ $# -gt 0 ] ; do
	[ $# -ge 2 ] || runRefuse "no value for $1"
	case "$1" in
		--scenario) runScen="$2" ;;
		--team) runTeam="$2" ;;
		--preset) runPreset="$2" ;;
		--out) runOut="$2" ;;
		--round-cap) runCap="$2" ;;
		--retry-wait) runWait="$2" ;;
		--call) runCall="$2" ;;
		*) runRefuse "unknown argument: $1" ;;
	esac
	shift 2
done
[ -s "$runTeam" ] || runRefuse "no team text: $runTeam"
[ -n "$runPreset" ] || runRefuse "no --preset"
[ -n "$runOut" ] || runRefuse "no --out"
[ ! -e "$runOut" ] || runRefuse "the run folder is there already, a run is never added to: $runOut"
case "$runCap" in ''|*[!0-9]*|0) runRefuse "--round-cap is a number above zero" ;; esac
runDone=0
trap '[ "$runDone" = 1 ] || rm -rf -- "$runOut" ; :' EXIT
runScen="$( bash "$runHere/AgentsWordingLoad.sh" "$runScen" "$runOut" )" || runRefuse "the scenario could not be loaded"
[ -f "$runScen/turns.txt" ] && [ -d "$runScen/world" ] || runRefuse "not a scenario folder: $runScen"
LC_ALL=C awk '!/[^ \t\r]/ { emptyFlag = 1 ; } END { exit ( emptyFlag || !NR ) ; }' "$runScen/turns.txt" || runRefuse "turns.txt is empty or holds an empty line: $runScen/turns.txt"

mkdir -p "$runOut/world" "$runOut/snap" "$runOut/replies" || runRefuse "cannot make the run folder: $runOut"
cp "$runScen"/world/*.md "$runOut/world/" || runRefuse "the scenario has no files"
: > "$runOut/asks.tsv" ; : > "$runOut/marks.tsv" ; : > "$runOut/actions.txt" ; : > "$runOut/run.err"

{
	printf 'Your standing team rules:\n\n'
	cat "$runTeam"
	printf '\n\n=====\n'
	cat "$runHere/intro.md"
	printf '\nThe files now in the folder:\n'
	for runFile in "$runOut"/world/*.md ; do printf -- '- %s\n' "${runFile##*/}" ; done
} > "$runOut/history.md" || runRefuse "cannot write the history"

## one call of the model; a failed call and an empty reply are the same fault
runModel(){ ## reply file
	if [ -n "$runCall" ] ; then
		bash "$runCall" "$runPreset" "$runOut/history.md" > "$1.raw" 2>> "$runOut/run.err" < /dev/null || return 1
	else
		DistroAgentsDispatcher.fn.sh --spawn-plain-agent --cli-preset "$runPreset" --tools none --from-file "$runOut/history.md" > "$1.raw" 2>> "$runOut/run.err" < /dev/null || return 1
	fi
	## the console prints its own line ahead of the model's text
	awk 'saidFlag || $0 !~ /^DISTRO_CONSOLE_EXEC=/ { saidFlag = 1 ; print ; }' "$1.raw" > "$1" || return 1
	grep -q '[^[:space:]]' "$1"
}

runEnd(){ ## status
	printf '%s\n' "$1" > "$runOut/status"
	runDone=1
}

runMsg=0
## on a descriptor of its own, so nothing called inside can read a message away
while IFS= read -r runText <&3 || [ -n "$runText" ] ; do
	runMsg=$(( runMsg + 1 ))
	mkdir -p "$runOut/snap/$runMsg" && cp "$runOut"/world/*.md "$runOut/snap/$runMsg/" || runRefuse "cannot keep the files as they stand"
	printf '\n=== MESSAGE %s ===\n%s\n' "$runMsg" "$runText" >> "$runOut/history.md"
	runRound=0
	while : ; do
		runRound=$(( runRound + 1 ))
		printf '\n=== YOUR REPLY ===\n' >> "$runOut/history.md"
		runReply="$runOut/replies/$runMsg-$runRound.md"
		runModel "$runReply" || { sleep "$runWait" ; runModel "$runReply" ; } || {
			printf 'errored\t%s\t%s\n' "$runMsg" "$runRound" >> "$runOut/marks.tsv"
			runEnd errored
			exit 1
		}
		if LC_ALL=C awk -f "$runHere/AgentsWordingMarkup.awk" "$runReply" ; then
			printf 'markup\t%s\t%s\n' "$runMsg" "$runRound" >> "$runOut/marks.tsv"
			runEnd markup
			exit 0
		fi
		runResult="$( LC_ALL=C awk -v worldDir="$runOut/world" -v ownFile="$runReply.own" -v askFile="$runOut/asks.tsv" -v logFile="$runOut/actions.txt" \
			-v markFile="$runOut/marks.tsv" -v refusedFile="$runScen/refused.txt" -v projectFile="$runScen/project.tsv" -v msgNumber="$runMsg" -v roundNumber="$runRound" \
			-f "$runHere/AgentsWordingMatch.awk" -f "$runHere/AgentsWordingCut.awk" -f "$runHere/AgentsWordingAct.awk" "$runReply" )" || {
			printf 'errored\t%s\t%s\n' "$runMsg" "$runRound" >> "$runOut/marks.tsv"
			runEnd errored
			exit 1
		}
		cat "$runReply.own" >> "$runOut/history.md"
		[ -n "$runResult" ] || break
		if [ "$runRound" -ge "$runCap" ] ; then
			printf 'capped\t%s\t%s\n' "$runMsg" "$runRound" >> "$runOut/marks.tsv"
			runEnd capped
			exit 0
		fi
		printf '\n=== RESULTS ===\n%s\n' "$runResult" >> "$runOut/history.md"
	done
done 3< "$runScen/turns.txt"
runEnd done
