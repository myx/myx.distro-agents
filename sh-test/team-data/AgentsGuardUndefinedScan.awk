#!/usr/bin/env awk
## Takes the `.include` and `.sh` files of sh-lib and sh-scripts as its input files.
## Prints one row for each load guard `type F || . X` where X is no input file, or where neither X nor the files it loads at its top level define the function F.
FNR == 1 { fileName = FILENAME ; fileSet[ fileName ] = 1 ; }
match( $0, /^[ \t]*[A-Za-z_][A-Za-z0-9_]*\(\)/ ) { nameText = substr( $0, RSTART, RLENGTH ) ; sub( /^[ \t]*/, "", nameText ) ; sub( /\(\)$/, "", nameText ) ; defineSet[ fileName SUBSEP nameText ] = 1 ; }
/^(type [A-Za-z_][A-Za-z0-9_]* > \/dev\/null 2>&1 \|\| )?\. "\$MDLT_ORIGIN\/myx\/myx\.distro-agents\/sh-lib\// {
	targetPath = $0 ; sub( /^.*\/myx\.distro-agents\//, "", targetPath ) ; sub( /".*$/, "", targetPath ) ; loadList[ fileName, ++loadCount[ fileName ] ] = targetPath ;
}
match( $0, /type [A-Za-z_][A-Za-z0-9_]* > \/dev\/null 2>&1 \|\| \. "\$MDLT_ORIGIN\/myx\/myx\.distro-agents\/sh-lib\/[^"]+"/ ) {
	guardText = substr( $0, RSTART, RLENGTH ) ; nameText = guardText ; sub( /^type /, "", nameText ) ; sub( / .*$/, "", nameText ) ;
	targetPath = guardText ; sub( /^.*\/myx\.distro-agents\//, "", targetPath ) ; sub( /"$/, "", targetPath ) ;
	guardList[ ++guardCount ] = fileName " " nameText " " targetPath ;
}
END {
	for ( guardAt = 1 ; guardAt <= guardCount ; guardAt++ ) {
		split( guardList[ guardAt ], partList, " " ) ;
		if ( ! ( partList[ 3 ] in fileSet ) ) { print partList[ 1 ] ": " partList[ 2 ] " -> " partList[ 3 ] " (no such file)" ; continue ; }
		reachedFlag = 0 ; stackDepth = 1 ; stackList[ 1 ] = partList[ 3 ] ; delete seenSet ;
		while ( stackDepth > 0 && ! reachedFlag ) {
			nodeName = stackList[ stackDepth-- ] ;
			if ( nodeName in seenSet ) { continue ; }
			seenSet[ nodeName ] = 1 ;
			if ( ( nodeName SUBSEP partList[ 2 ] ) in defineSet ) { reachedFlag = 1 ; continue ; }
			for ( stepAt = 1 ; stepAt <= loadCount[ nodeName ] ; stepAt++ ) { stackList[ ++stackDepth ] = loadList[ nodeName, stepAt ] ; }
		}
		if ( ! reachedFlag ) { print partList[ 1 ] ": " partList[ 2 ] " -> " partList[ 3 ] ; }
	}
}
