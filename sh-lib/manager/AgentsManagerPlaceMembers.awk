## Takes with awk -F TAB -v OFS TAB the machine's members registry twice (the first pass reads the roots, the second the rows), with -v placePath and -v placeReal (the place, as written and through its links) and
## in the environment MDAT_MANAGER_PLACE_HOMES (the member homes registry); gives `member TAB <name> TAB <kind> TAB <home: the place or elsewhere> TAB <link kind> TAB <fifth field>` a row for each member whose root is the place.
## A member's home is the one the homes registry names, else the one it is linked from source in, else the first that has it.
BEGIN {
	homesFile = ENVIRON["MDAT_MANAGER_PLACE_HOMES"]
	while ( homesFile != "" && ( getline homeLine < homesFile ) > 0 ) { split( homeLine, partList, "\t" ) ; sub( /\/+$/, "", partList[2] ) ; homeMap[partList[1]] = partList[2] ; }
}
function fieldText( cellText ) { gsub( /[ \t]+/, "_", cellText ) ; return ( cellText == "" ) ? "-" : cellText ; }
NR == FNR {
	if ( NF >= 3 && $1 != "" ) {
		rootPath = $2 ; sub( /\/+$/, "", rootPath )
		if ( !( $1 in firstMap ) ) firstMap[$1] = rootPath
		if ( $3 == "source-symlink" && !( $1 in linkedMap ) ) linkedMap[$1] = rootPath
	}
	next
}
NF >= 3 && $1 != "" && !( $1 in seenMap ) {
	rootPath = $2 ; sub( /\/+$/, "", rootPath )
	if ( rootPath != placePath && rootPath != placeReal ) next
	seenMap[$1] = 1
	kindName = $1 ; sub( /-.*$/, "", kindName )
	homePath = ( $1 in homeMap ) ? homeMap[$1] : ( ( $1 in linkedMap ) ? linkedMap[$1] : firstMap[$1] )
	print "member", fieldText( $1 ), fieldText( kindName ), ( homePath == placePath || homePath == placeReal ) ? fieldText( placePath ) : "elsewhere", fieldText( $3 ), fieldText( $5 )
}
