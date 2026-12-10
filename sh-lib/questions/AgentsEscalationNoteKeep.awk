#!/usr/bin/env awk

# Takes a verdict note, with NOTE_KEYS in the environment: keys, one a line. Prints the note without the lines of those keys.

BEGIN {
	keyTotal = split( ENVIRON["NOTE_KEYS"], keyList, "\n" ) ;
	for ( keyIndex = 1 ; keyIndex <= keyTotal ; keyIndex++ ) { if ( keyList[keyIndex] != "" ) { dropKey[keyList[keyIndex]] = 1 ; } ; } ;
}

{ lineKey = $0 ; sub( /: .*$/, "", lineKey ) ; if ( ! ( lineKey in dropKey ) ) { print ; } ; }
