#!/usr/bin/env awk

# Takes a rendered thread. Gives the id of each `[file: <id> ...]` annotation of an audio file, one a line.
{
	lineText = $0 ;
	while ( ( atPos = index( lineText, "[file: " ) ) > 0 ) {
		restText = substr( lineText, atPos + 7 ) ;
		idText = restText ; sub( / .*/, "", idText ) ;
		annText = restText ; sub( /\].*/, "", annText ) ;
		if ( annText ~ /, audio\// ) { print idText ; }
		lineText = substr( restText, length( annText ) + 2 ) ;
	}
}
