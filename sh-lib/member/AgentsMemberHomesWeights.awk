## Takes the magic-team declares on stdin (`<project> <kind>:<part>:...`); gives `<member> TAB <count>`: a team-member line counts for its folder's name, a permissions line for its member field.
{
	restText = $0 ; sub( /^[^ ]* /, "", restText ) ; partCount = split( restText, partList, ":" )
	if ( partList[1] == "team-member" && partCount >= 3 ) {
		homePath = partList[2] ; for ( partIndex = 3 ; partIndex < partCount ; partIndex++ ) homePath = homePath ":" partList[partIndex]
		sub( /\/+$/, "", homePath ) ; sub( /.*\//, "", homePath )
		if ( homePath != "" ) memberCount[homePath]++
	} else if ( partList[1] == "permissions" && partCount >= 5 && partList[5] != "" ) {
		memberCount[partList[5]]++
	}
}
END { for ( memberName in memberCount ) print memberName "\t" memberCount[memberName] ; }
