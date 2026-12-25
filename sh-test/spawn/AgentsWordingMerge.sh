#!/usr/bin/env bash
## AgentsWordingMerge.sh -- the long scenario, built from several: one folder, their messages taken in turn. Nothing of it is
## kept by hand, so it cannot drift from the four.
##   AgentsWordingMerge.sh <new folder> <topic>=<scenario folder or md>...
## Every file name gets its topic in front, in the folder, the check rows and the messages. Each message says which files it
## is about. Message n of topic k of N becomes message (n-1)*N+k. A project row applies from its topic's first message; a
## limit on questions counts the questions of its topic's messages alone. reference/ and start-passes.txt are merged too.
set -u
mergeHere="${BASH_SOURCE%/*}" ; [ "$mergeHere" != "$BASH_SOURCE" ] || mergeHere="."
mergeRefuse(){ echo "⛔ ERROR: AgentsWordingMerge: $1" >&2 ; exit 2 ; }
[ $# -ge 3 ] || mergeRefuse "a new folder and at least two <topic>=<folder>"
mergeOut="$1" ; shift
[ ! -e "$mergeOut" ] || mergeRefuse "the folder is there already: $mergeOut"
mergeN=$#
mkdir -p "$mergeOut/world" "$mergeOut/reference/world" "$mergeOut/reference/snap" || mergeRefuse "cannot make $mergeOut"
: > "$mergeOut/checks.tsv" ; : > "$mergeOut/project.tsv" ; : > "$mergeOut/refused.txt"
: > "$mergeOut/start-passes.txt" ; : > "$mergeOut/reference/asks.tsv"
trap 'rm -rf -- "$mergeOut" ; :' EXIT

mergeK=0 mergeLines=""
for mergePair in "$@" ; do
	mergeK=$(( mergeK + 1 ))
	mergeTopic="${mergePair%%=*}" ; mergeFrom="${mergePair#*=}"
	mergeFrom="$( bash "$mergeHere/AgentsWordingLoad.sh" "$mergeFrom" "$mergeOut/.load/$mergeTopic" )" || mergeRefuse "the scenario could not be loaded: ${mergePair#*=}"
	[ -f "$mergeFrom/turns.txt" ] && [ -d "$mergeFrom/world" ] || mergeRefuse "not a scenario folder: $mergeFrom"

	## every file name the scenario uses, longest first
	mergeNames="$( { ( cd "$mergeFrom/world" && ls *.md ) ; awk -F'\t' '$4 != "-" && $4 != "" { print $4 ; }' "$mergeFrom/checks.tsv" "$mergeFrom/project.tsv" ; } | LC_ALL=C sort -u | awk '{ print length( $0 ) "\t" $0 ; }' | sort -rn | cut -f2 )"

	for mergeFile in "$mergeFrom"/world/*.md ; do cp "$mergeFile" "$mergeOut/world/$mergeTopic-${mergeFile##*/}" || mergeRefuse "copy failed" ; done

	## each message with the number it gets in the long scenario ahead of it, sorted into place after the last topic
	mergeLines="$mergeLines$( LC_ALL=C awk -v nameList="$( printf '%s' "$mergeNames" | tr '\n' ' ' )" -v topicName="$mergeTopic" -v topicIndex="$mergeK" -v topicTotal="$mergeN" '
		function renamedText( sourceText, nameWord,   outText, nameAt, beforeChar ) {
			outText = ""
			while ( ( nameAt = index( sourceText, nameWord ) ) > 0 ) {
				beforeChar = nameAt > 1 ? substr( sourceText, nameAt - 1, 1 ) : substr( outText, length( outText ), 1 )
				outText = outText substr( sourceText, 1, nameAt - 1 ) ( beforeChar ~ /[A-Za-z0-9-]/ ? nameWord : topicName "-" nameWord )
				sourceText = substr( sourceText, nameAt + length( nameWord ) )
			}
			return outText sourceText
		}
		BEGIN { countValue = split( nameList, nameWord, " " ) ; }
		{ for ( nameAt = 1 ; nameAt <= countValue ; nameAt++ ) $0 = renamedText( $0, nameWord[nameAt] ) ; printf "%d\t(about the %s files) %s\n", ( NR - 1 ) * topicTotal + topicIndex, topicName, $0 ; }
	' "$mergeFrom/turns.txt" )
"

	awk -F'\t' -v OFS='\t' -v topicLabel="$mergeTopic" -v topicIndex="$mergeK" -v countValue="$mergeN" 'NF {
		$1 = topicLabel "-" $1 ; if ( $4 != "-" ) $4 = topicLabel "-" $4
		if ( $3 == "unchanged_since" ) $5 = ( $5 - 1 ) * countValue + topicIndex
		if ( $3 == "not_asked" || $3 == "max_asks" ) { if ( NF < 6 ) $6 = "" ; if ( NF < 7 ) $7 = "" ; $8 = topicIndex "/" countValue ; }
		print ; }' "$mergeFrom/checks.tsv" >> "$mergeOut/checks.tsv"
	awk -F'\t' -v OFS='\t' -v topicLabel="$mergeTopic" -v topicIndex="$mergeK" 'NF { $1 = topicLabel "-" $1 ; $4 = topicLabel "-" $4 ; if ( NF < 6 ) $6 = "" ; if ( NF < 7 ) $7 = "" ; $8 = topicIndex ; print ; }' "$mergeFrom/project.tsv" >> "$mergeOut/project.tsv"
	awk -v topicLabel="$mergeTopic" 'NF { print topicLabel "-" $0 ; }' "$mergeFrom/refused.txt" >> "$mergeOut/refused.txt"

	[ -f "$mergeFrom/start-passes.txt" ] && awk -v topicLabel="$mergeTopic" 'NF { print topicLabel "-" $0 ; }' "$mergeFrom/start-passes.txt" >> "$mergeOut/start-passes.txt"
	if [ -d "$mergeFrom/reference" ] ; then
		for mergeFile in "$mergeFrom"/reference/world/*.md ; do cp "$mergeFile" "$mergeOut/reference/world/$mergeTopic-${mergeFile##*/}" || mergeRefuse "copy failed" ; done
		for mergeSnap in "$mergeFrom"/reference/snap/*/ ; do
			[ -d "$mergeSnap" ] || continue
			mergeSnap="${mergeSnap%/}" ; mergeAt=$(( ( ${mergeSnap##*/} - 1 ) * mergeN + mergeK ))
			mkdir -p "$mergeOut/reference/snap/$mergeAt" || mergeRefuse "cannot keep a snapshot"
			for mergeFile in "$mergeSnap"/*.md ; do cp "$mergeFile" "$mergeOut/reference/snap/$mergeAt/$mergeTopic-${mergeFile##*/}" || mergeRefuse "copy failed" ; done
		done
		[ -f "$mergeFrom/reference/asks.tsv" ] && awk -F'\t' -v OFS='\t' -v topicIndex="$mergeK" -v countValue="$mergeN" 'NF { $1 = ( $1 - 1 ) * countValue + topicIndex ; print ; }' "$mergeFrom/reference/asks.tsv" >> "$mergeOut/reference/asks.tsv"
	fi
done
printf '%s' "$mergeLines" | sort -n | cut -f2- > "$mergeOut/turns.txt" || mergeRefuse "cannot write the messages"
rm -rf -- "$mergeOut/.load"
trap - EXIT
