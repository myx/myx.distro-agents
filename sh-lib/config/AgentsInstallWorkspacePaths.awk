#!/usr/bin/env awk

# Takes a generated `.code-workspace` file. Gives the value of each `"path": "<value>"` pair it holds, one a line, in file order.
{
	restText = $0 ;
	while ( match( restText, /"path"[ \t]*:[ \t]*"[^"]*"/ ) ) {
		pathValue = substr( restText, RSTART, RLENGTH ) ; sub( /^"path"[ \t]*:[ \t]*"/, "", pathValue ) ; sub( /"$/, "", pathValue ) ; print pathValue ;
		restText = substr( restText, RSTART + RLENGTH ) ;
	} ;
}
