#!/usr/bin/env awk

# Takes -v featureId and an epic file. Gives the text of each numbered `N. <text>` line of the `## <featureId> ` section, a line each. Any heading ends the section.
index( $0, "## " featureId " " ) == 1 { inFeature = 1 ; next ; }
inFeature && /^#+/ { exit ; }
inFeature && /^[0-9]+\. / {
	itemText = $0 ; sub( /^[0-9]+\. +/, "", itemText ) ; sub( /[ \t\r]+$/, "", itemText ) ;
	if ( itemText != "" ) { print itemText ; }
}
