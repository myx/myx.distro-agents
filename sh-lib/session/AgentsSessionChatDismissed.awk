## Takes a session chat file and -v wantMember; gives the ISO stamp of the last block of another whose whole body, one line, told that member DISMISSED. Gives an empty line for none.
function settleBlock() { if ( heldOne && bodyCount == 1 && bodyText ~ /^DISMISSED[.!]?$/ ) { newestAt = heldAt ; } ; heldOne = 0 ; }
/^20[0-9][0-9]-[0-9][0-9]-[0-9][0-9]T[0-9:]+Z [^ ]+ -> / {
	settleBlock() ;
	toPart = $0 ; sub( /^[^ ]+ [^ ]+ -> /, "", toPart ) ; sub( /:[ ]*$/, "", toPart ) ;
	toCount = split( toPart, toName, /, */ ) ;
	for ( toAt = 1 ; toAt <= toCount ; toAt++ ) { if ( toName[toAt] == wantMember && $2 != wantMember ) { heldOne = 1 ; } ; } ;
	heldAt = $1 ; bodyCount = 0 ; bodyText = "" ; next ;
}
heldOne && NF { bodyCount++ ; bodyText = $0 ; sub( /^[ ]+/, "", bodyText ) ; sub( /[ ]+$/, "", bodyText ) ; }
END { settleBlock() ; print newestAt ; }
