#!/usr/bin/env awk
# Prints the stored position from a sweep-state note's own frontmatter.
#
# With no key (`-v keyName=`), it prints `last_swept_ts:` and behaves exactly as before.
# With a key, it prints `source-<key>-last-swept-ts:` and falls back to
# `last_swept_ts:` when that source has no position of its own.
#
# With `-v listMode=list` it prints every stored per-source position instead, one
# `<key><TAB><ts>` a line, and no key is read. A caller that has to hand a floor
# to a scan before that scan has enumerated its sources reads this.
#
# Three outcomes, told apart by exit status:
#   rc 0 -- found; the value is on stdout (in list mode: at least one source).
#   rc 3 -- a frontmatter block carrying no position for this key or fallback
#           (in list mode: no per-source position at all).
#   rc 1 -- no frontmatter block at all.
BEGIN { wantHeader = "last_swept_ts:" ; keyGiven = ( keyName != "" ) ; listFlag = ( listMode == "list" ) ; }
NR == 1 && $0 == "---" { inFront = 1 ; sawFront = 1 ; next ; }
inFront && $0 == "---" { inFront = 0 ; next ; }
inFront && listFlag && match($0, /^source-.*-last-swept-ts:/) {
	markText = substr($0, 1, RLENGTH)
	storedValue = substr($0, RLENGTH + 1)
	gsub(/^[ \t]+|[ \t]+$/, "", storedValue)
	gsub(/^"|"$/, "", storedValue)
	sourceKey = substr(markText, length("source-") + 1, length(markText) - length("source-") - length("-last-swept-ts:"))
	if ( sourceKey != "" && storedValue != "" ) { rowList[++rowCount] = sourceKey "\t" storedValue ; }
	next
}
inFront && !listFlag && keyGiven && index($0, "source-" keyName "-last-swept-ts:") == 1 {
	storedValue = substr($0, length("source-" keyName "-last-swept-ts:") + 1)
	gsub(/^[ \t]+|[ \t]+$/, "", storedValue)
	gsub(/^"|"$/, "", storedValue)
	if ( storedValue != "" ) { foundValue = storedValue ; haveKey = 1 ; }
}
inFront && !listFlag && index($0, wantHeader) == 1 {
	storedValue = substr($0, length(wantHeader) + 1)
	gsub(/^[ \t]+|[ \t]+$/, "", storedValue)
	gsub(/^"|"$/, "", storedValue)
	if ( storedValue != "" ) { fallbackValue = storedValue ; }
}
END {
	if ( ! sawFront ) { exit 1 ; }
	if ( listFlag ) {
		if ( rowCount == 0 ) { exit 3 ; }
		for ( rowIndex = 1 ; rowIndex <= rowCount ; rowIndex++ ) { print rowList[rowIndex] ; }
		exit 0
	}
	if ( haveKey ) { print foundValue ; exit 0 ; }
	if ( fallbackValue != "" ) { print fallbackValue ; exit 0 ; }
	exit 3
}
