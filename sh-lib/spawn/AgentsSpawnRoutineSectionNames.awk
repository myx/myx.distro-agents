## Takes one routine file; gives the name of each of its `# ` sections after the title, one a line, the contents section left out.
NR == 1 && $0 == "---" { inFront = 1 ; next ; }
inFront && $0 == "---" { inFront = 0 ; next ; }
inFront { next ; }
/^# / {
	sectionName = substr( $0, 3 ) ; sub( /[ \t]+$/, "", sectionName ) ;
	if ( ++titleCount == 1 ) { next ; }
	if ( sectionName == "Contents" ) { next ; }
	print sectionName ;
}
