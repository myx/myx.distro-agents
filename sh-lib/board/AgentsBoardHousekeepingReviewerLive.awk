## Takes the 13-word session rows the housekeeping pass measured and -v wantSession; gives `live` where a row of that session
## runs (twelfth word) or waits (thirteenth), `ended` where it has rows and none lives, nothing where it has no row.
NF == 13 && $2 == wantSession { sawRow = 1 ; if ( $12 == "running" || $13 == "waiting" ) { sawLive = 1 ; } ; }
END { if ( sawLive ) { print "live" ; } else if ( sawRow ) { print "ended" ; } ; }
