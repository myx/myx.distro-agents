#!/usr/bin/env bash
## Behavioural check on the plain-language floor of the spawn brief's mechanical block: the template
## `sh-lib/templates/spawn-brief.document.format.md` is what every spawn receives, so the floor binds it as it binds a
## brief. Held, over the block as the filler emits it with its tags stripped: every sentence is at most 25 words, no line
## holds more than six sentences, a line that is not a list item never carries a run of instructions, and every list item
## is one sentence of at most 20 words. Offline; the template is read, never run.
set -u
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigTemplate="$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/templates/spawn-brief.document.format.md"
[ -f "$rigTemplate" ] || { echo "⛔ ERROR: the brief template is not in the package: $rigTemplate -- refusing to report a result" >&2 ; exit 1 ; }
rigPassCount=0
rigFailCount=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then
		printf '  PASS  %s\n' "$1" ; rigPassCount=$(( rigPassCount + 1 ))
	else
		printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFailCount=$(( rigFailCount + 1 ))
	fi
}
. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsSpawnBriefFloorCheck )" || exit 1
trap 'rm -rf -- "$rigTmp"' EXIT
## The block as the filler emits it: from SPAWN-PREPARE-BRIEF to its closing line, its tags stripped.
awk -v wantText= -f "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/session/AgentsSpawnBriefBlock.awk" "$rigTemplate" > "$rigTmp/block"
## Each measure prints `within` when it holds, else the offending size and words.
rigWithin(){ ## limit, sentence... -- within, or over with its size
	local bound="$1" ; shift
	local sentence words
	for sentence in "$@" ; do
		words="$( printf '%s' "$sentence" | awk '{ print NF + 0 ; }' )"
		[ "$words" -le "$bound" ] || { printf 'over: %s words: %s\n' "$words" "$sentence" ; return 0 ; }
	done
	printf 'within\n'
}
rigLines=() rigItems=()
while IFS= read -r rigLine ; do
	[ -z "$rigLine" ] || rigLines+=( "$rigLine" )
done < "$rigTmp/block"
while IFS= read -r rigItem ; do
	[ -z "$rigItem" ] || rigItems+=( "$rigItem" )
done < <( LC_ALL=C awk '/^- [^{]/ { sub( /^- /, "" ) ; gsub( /\{\{[a-z-]+\}\}/, "slot" ) ; gsub( /\[(own|native|lock|scan)\]/, "" ) ; print ; }' "$rigTmp/block" | awk -f "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/session/AgentsSentenceParts.awk" )
rigAssert "the block was read whole, to its closing line" "$( tail -1 "$rigTmp/block" )" "When done, hand back and Wait until dismissed."
rigAssert "no sentence of it is over 25 words" "$( rigWithin 25 "${rigLines[@]}" )" within
rigAssert "no line holds more than six sentences" "$( awk -v boundCount=6 -f "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/session/AgentsLineSentenceMost.awk" "$rigTmp/block" )" within
rigAssert "a line that is not a list item holds no run of instructions: six sentences at most" "$( LC_ALL=C awk -v boundCount=6 -f "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/session/AgentsParagraphSentenceMost.awk" "$rigTmp/block" )" within
rigAssert "every sentence of a list item is at most 20 words" "$( rigWithin 20 ${rigItems[@]+"${rigItems[@]}"} )" within

if [ "$rigFailCount" -ne 0 ] ; then
	printf '⛔ SPAWN BRIEF FLOOR CHECK FAILED: %d of %d assertion(s)\n' "$rigFailCount" "$(( rigPassCount + rigFailCount ))"
	exit 1
fi
printf 'SPAWN_BRIEF_FLOOR: OK (%d assertions, offline)\n' "$rigPassCount"
