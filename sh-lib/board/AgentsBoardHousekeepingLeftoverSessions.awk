## Takes the 13-word session rows the housekeeping pass measured, then the list of sessions that keep a detached process; gives
## `<session> rowed` for a session of a row that is gone or remote and closed with a spawn id, and `<session> listed` for a listed session with no row.
NR == FNR {
	if ( NF == 13 ) {
		hasRow[$2] = 1 ;
		if ( ( $12 == "gone" || $12 == "remote" ) && $6 ~ /^spawn-/ && $8 != "-" ) { print $2 " rowed" ; }
	}
	next ;
}
! ( $1 in hasRow ) { print $1 " listed" ; }
