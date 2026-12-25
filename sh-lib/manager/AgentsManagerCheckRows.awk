#!/usr/bin/awk -f
##
## AgentsManagerCheckRows.awk -- the result lines of one check of the setup as rows: for
## --manager-check-run (AgentsTools.ManagerCheck.decl.include). On standard input what
## `--owner-setup-<domain> --check` printed, text for a person. NOTHING IS DECIDED HERE: no
## check is made, no state is changed and none is weighed. A line is only put into fields.
##
##   -v domainName=<name>     the domain the text is of: the second field of every row.
##   -v capitalWords=<words>  the words of a key that stand whole in capitals in its label.
##
## What is read of the text:
##   `## <words>`                a heading: the section of the result lines under it;
##   `<KEY>: OK|WARN|FAIL ...`   a result line: one row, with what follows the state as the
##                               first of its reason;
##   `  fix: <command>`          under a result line: its remedy;
##   `  <word>: <text>`          under a result line: more of its reason, in the check's own
##                               words; the word itself is kept but for warn, fail and note;
##   a line set further in       goes on with the line above it.
## Any other line is no result and is left out. Prints one row a result line:
##   `check`, domain, section, key, label, state, reason, remedy
## the label the words of the key, capitalised; the state `ok`, `warn` or `fail`. Every field
## is one field: a run of whitespace in it reads `_`, and an empty one `-`. The remedy, the
## last, is a command to run: its blanks are kept, one where a run of them stood.
##

BEGIN {
	OFS = "\t" ; sectionName = "" ; haveRow = 0
	wordCount = split( capitalWords, capitalList, " " )
	for ( wordAt = 1 ; wordAt <= wordCount ; wordAt++ ) inCapitals[capitalList[wordAt]] = 1
}

function fieldText( lineText ) {
	gsub( /^[ \t]+|[ \t]+$/, "", lineText )
	gsub( /[ \t]+/, "_", lineText )
	return ( lineText == "" ) ? "-" : lineText
}

function labelOf( checkKey,    wordCount, wordList, wordAt, lineText ) {
	wordCount = split( checkKey, wordList, /[_-]+/ ) ; lineText = ""
	for ( wordAt = 1 ; wordAt <= wordCount ; wordAt++ ) {
		if ( wordList[wordAt] == "" ) continue
		lineText = lineText ( lineText == "" ? "" : " " ) ( ( toupper( wordList[wordAt] ) in inCapitals ) ? toupper( wordList[wordAt] ) : toupper( substr( wordList[wordAt], 1, 1 ) ) tolower( substr( wordList[wordAt], 2 ) ) )
	}
	return lineText
}

function flushRow() {
	if ( !haveRow ) return
	gsub( /^[ \t]+|[ \t]+$/, "", remedyText ) ; gsub( /[ \t]+/, " ", remedyText )
	print "check", fieldText( domainName ), fieldText( sectionName ), fieldText( checkKey ), fieldText( labelOf( checkKey ) ), checkState, fieldText( reasonText ), ( remedyText == "" ) ? "-" : remedyText
	haveRow = 0
}

/^## / { flushRow() ; sectionName = substr( $0, 4 ) ; next ; }

/^[A-Z][A-Z0-9_]*: (OK|WARN|FAIL)( |$)/ {
	flushRow()
	haveRow = 1 ; checkKey = $0 ; sub( /:.*$/, "", checkKey )
	restText = $0 ; sub( /^[A-Z][A-Z0-9_]*: /, "", restText )
	checkState = ( restText ~ /^OK/ ) ? "ok" : ( restText ~ /^WARN/ ) ? "warn" : "fail"
	sub( /^(OK|WARN|FAIL)[ ]*/, "", restText )
	reasonText = restText ; remedyText = "" ; lastPart = "reason"
	next
}

haveRow && /^[ \t]+[a-z][a-z-]*:( |$)/ {
	lineText = $0 ; sub( /^[ \t]+/, "", lineText )
	tagText = lineText ; sub( /:.*$/, "", tagText ) ; sub( /^[a-z-]+:[ ]*/, "", lineText )
	if ( tagText == "fix" ) { remedyText = remedyText ( remedyText == "" ? "" : " " ) lineText ; lastPart = "remedy" ; }
	else {
		if ( tagText != "warn" && tagText != "fail" && tagText != "note" ) lineText = tagText ": " lineText
		reasonText = reasonText ( reasonText == "" ? "" : " " ) lineText ; lastPart = "reason"
	}
	next
}

haveRow && /^[ \t]+[^ \t]/ {
	lineText = $0 ; sub( /^[ \t]+/, "", lineText )
	if ( lastPart == "remedy" ) remedyText = remedyText " " lineText ; else reasonText = reasonText ( reasonText == "" ? "" : " " ) lineText
	next
}

/^[^ \t]/ { flushRow() ; }

END { flushRow() ; }
