## For AgentsEventTrackPostCheck: how many tools' lines lead with their own description.
## Takes: RIG_NAMES in the environment, then the post. Gives: the count. Each tool not led is said on stderr.
BEGIN { nameCount = split( ENVIRON["RIG_NAMES"], toolName ) ; }
{ for ( nameNo = 1 ; nameNo <= nameCount ; nameNo++ ) { if ( index( $0, "Intent for " toolName[nameNo] " — " ) > 0 ) { lineCount[nameNo]++ ; } ; } ; }
END {
	for ( nameNo = 1 ; nameNo <= nameCount ; nameNo++ ) { if ( lineCount[nameNo] == 1 ) { ledCount++ ; } else { print "        not led: " toolName[nameNo] > "/dev/stderr" ; } ; }
	print ledCount + 0 ;
}
