#!/usr/bin/env awk

# Takes the pending and blocked item files of the board. Gives `<state><TAB><item><TAB><epic><TAB><feature id>` for each item whose body names `Tracking document: <epic>, feature <id>` and holds no line saying `feature <id> reads done in <epic>`.
function flushRow() {
	if ( itemName != "" && epicName != "" && ! index( markText, "feature " featureId " reads done in " epicName ) ) { print stateName "\t" itemName "\t" epicName "\t" featureId ; }
}
FNR == 1 { flushRow() ; partCount = split( FILENAME, pathParts, "/" ) ; itemName = pathParts[partCount] ; stateName = pathParts[partCount - 1] ; epicName = "" ; featureId = "" ; markText = "" ; }
epicName == "" && /^([-*] )?Tracking document: [^,]+, feature S[0-9]+(\.[0-9]+)?[ \t]*$/ {
	lineText = $0 ; sub( /^([-*] )?Tracking document: /, "", lineText ) ; sub( /[ \t]+$/, "", lineText ) ;
	epicName = lineText ; sub( /, feature .*$/, "", epicName ) ; featureId = lineText ; sub( /^.*, feature /, "", featureId ) ; next ;
}
index( $0, " reads done in " ) { markText = markText "\n" $0 ; }
END { flushRow() ; }
