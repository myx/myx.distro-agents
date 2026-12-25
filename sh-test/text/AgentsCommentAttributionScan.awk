#!/usr/bin/env awk
## Takes the lines `<file>:<line>:<comment text>` that `grep -n` prints, and the field separator `:`.
## Prints `<file>:<line>:<text>` for each comment line that states a red or green outcome against a bare date, a past state, or an owner beside a bare date.
{
	scanLine = $0 ; sub( /^[^:]*:[0-9]*:/, "", scanLine ) ; scanLow = tolower( scanLine ) ;
	if ( scanLow ~ /(^|[^a-z])(red|green)[[:space:]]+still([^a-z]|$)/ || scanLow ~ /(^|[^a-z])still[[:space:]]+(red|green)([^a-z]|$)/ || index( scanLow, "as it then stood" ) > 0 ) { print $1 ":" $2 ":" scanLine ; next ; }
	if ( scanLow ~ /20[0-9][0-9]-[0-9][0-9]-[0-9][0-9]([^0-9T]|$)/ && scanLow ~ /(^|[^a-z])(red|green)([^a-z]|$)/ ) { print $1 ":" $2 ":" scanLine ; next ; }
	## An owner, then a bare date starting within 80 characters and before any closing paren: the two rules the grep beside states as `[^)]{0,80}`.
	if ( match( scanLine, /(human-)?owner/ ) ) {
		scanRest = substr( scanLine, RSTART + RLENGTH, 95 ) ; sub( /\).*/, "", scanRest ) ;
		if ( match( scanRest, /20[0-9][0-9]-[0-9][0-9]-[0-9][0-9]([^0-9T]|$)/ ) && RSTART <= 81 ) { print $1 ":" $2 ":" scanLine ; } ;
	} ;
}
