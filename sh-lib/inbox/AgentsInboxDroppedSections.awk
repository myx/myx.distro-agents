#!/usr/bin/env awk

# Takes the earlier item, then the new body on `-`. Gives `, replacing the earlier body and dropping the sections: <list>` where a `## ` section of the earlier item is not in the new body; nothing otherwise.
NR == FNR { if ( $0 == "---" ) { fenceCount++ ; next ; } ; if ( fenceCount >= 2 && $0 ~ /^## / ) { earlierList[++earlierCount] = $0 ; } ; next ; }
{ if ( $0 ~ /^## / ) { standsSet[$0] = 1 ; } ; }
END {
	for ( sectionAt = 1 ; sectionAt <= earlierCount ; sectionAt++ ) {
		if ( !( earlierList[sectionAt] in standsSet ) ) { goneText = goneText ( goneText == "" ? "" : ", " ) earlierList[sectionAt] ; } ;
	} ;
	if ( goneText != "" ) { print ", replacing the earlier body and dropping the sections: " goneText ; } ;
}
