## AgentsTestSignalsCheck: the signals of the named files that no line of the list covers.
## Takes (with -F "|"): the list (`file|times|text|reason`), then the files. Gives: one line per signal not
## listed and per list line whose count the code does not match; nothing where all agree.
function guardSignal( signalText,    signalWord, textBefore, textAfter, lastWord ) {
	while ( match( signalText, /pkill|killall|killpg|kill|\.terminate[ \t]*\(|\.send_signal[ \t]*\(/ ) ) {
		signalWord = substr( signalText, RSTART, RLENGTH ) ;
		textBefore = substr( signalText, 1, RSTART - 1 ) ;
		textAfter = substr( signalText, RSTART + RLENGTH ) ;
		signalText = textAfter ;
		if ( substr( signalWord, 1, 1 ) == "." ) { return 1 ; }
		if ( textBefore ~ /[A-Za-z0-9_]$/ || textAfter ~ /^[A-Za-z0-9_-]/ ) { continue ; }
		if ( textAfter ~ /^[ \t]*\(/ ) {
			if ( textAfter ~ /^[ \t]*\([ \t]*0[ \t]*,/ || textAfter ~ /^[ \t]*\([^,()]*,[ \t]*0[ \t]*\)/ ) { continue ; }
			return 1 ;
		}
		if ( textBefore ~ /\.$/ ) { continue ; }
		if ( textAfter != "" && textAfter !~ /^[ \t]/ ) { continue ; }
		sub( /[ \t]+$/, "", textBefore ) ;
		lastWord = textBefore ; sub( /^.*[^A-Za-z0-9_-]/, "", lastWord ) ;
		if ( textBefore == "" || textBefore ~ /[;&|(){!`\047"]$/ || lastWord ~ /^(do|then|else|elif|if|while|until|builtin|command|exec|-exec|xargs|nohup|time|sudo|and|or|unless)$/ ) {
			if ( textAfter ~ /^[ \t]+-0([ \t]|$)/ || textAfter ~ /^[ \t]+-l([ \t]|$)/ || textAfter ~ /^[ \t]+-s[ \t]+0([ \t]|$)/ || textAfter ~ /^[ \t]+0[ \t]*(,|=>)/ ) { continue ; }
			return 1 ;
		}
	}
	return 0 ;
}
FNR == NR {
	if ( $0 == "" ) { next ; }
	if ( NF != 4 || $2 !~ /^[0-9]+$/ || $3 == "" || $4 == "" ) { print "LIST: not `file|times|text|reason`: " $0 ; next ; }
	listTotal++ ; listFile[listTotal] = $1 ; listWant[listTotal] = $2 + 0 ; listText[listTotal] = $3 ; listGot[listTotal] = 0 ;
	next ;
}
{
	lineText = $0 ; sub( /^[ \t]+/, "", lineText ) ;
	if ( substr( lineText, 1, 1 ) == "#" ) { next ; }
	if ( lineText !~ /kill|\.terminate|\.send_signal/ ) { next ; }
	## the longest text of the list first, so no signal is taken for the start of a longer one
	do {
		bestAt = 0 ; bestLen = 0 ;
		for ( listAt = 1 ; listAt <= listTotal ; listAt++ ) {
			if ( listFile[listAt] == FILENAME && length( listText[listAt] ) > bestLen && index( lineText, listText[listAt] ) ) { bestAt = listAt ; bestLen = length( listText[listAt] ) ; }
		}
		if ( bestAt ) {
			textAt = index( lineText, listText[bestAt] ) ; listGot[bestAt]++ ;
			lineText = substr( lineText, 1, textAt - 1 ) " " substr( lineText, textAt + bestLen ) ;
		}
	} while ( bestAt ) ;
	if ( guardSignal( lineText ) ) { print "NOT ON THE LIST: " FILENAME ":" FNR ": " $0 ; }
}
END {
	for ( listAt = 1 ; listAt <= listTotal ; listAt++ ) {
		if ( listGot[listAt] != listWant[listAt] ) { print "LIST: " listFile[listAt] " holds `" listText[listAt] "` " listGot[listAt] " time(s), the list says " listWant[listAt] ; }
	}
}
