#!/usr/bin/env awk

# Takes -v identityName, -v authUserId, -v personaName, the environment ROSTER_HANDLES (`<id><TAB><handle>` rows) and conversation records (tab-separated: id, is_im, is_mpim, user, is_user_deleted, is_member, latest). Gives a `CONV|...` line for each direct conversation or channel the identity is in, a `USER|<id>|<handle>` line for each party the roster names, and a `COUNT=<n>` line.
BEGIN {
	rowCount = split( ENVIRON["ROSTER_HANDLES"], handleRows, "\n" ) ;
	for ( rowAt = 1 ; rowAt <= rowCount ; rowAt++ ) {
		if ( handleRows[rowAt] == "" ) { continue ; } ;
		split( handleRows[rowAt], handleFields, "\t" ) ;
		handleOf[handleFields[1]] = handleFields[2] ;
	} ;
	convCount = 0 ;
}
$1 == "" { next ; }
{
	kindName = ( $3 == "true" ) ? "mpim" : ( ( $2 == "true" ) ? "im" : "other" ) ;
	if ( kindName == "other" && $6 != "true" ) { next ; } ;
	whoName = ( $4 == "" ) ? "-" : $4 ;
	handleName = ( whoName in handleOf && handleOf[whoName] != "" ) ? handleOf[whoName] : "-" ;
	printf( "CONV|identity=%s|auth=%s|id=%s|kind=%s|counterparty=%s|handle=%s|counterparty-deleted=%s|latest=%s\n", identityName, authUserId, $1, kindName, whoName, handleName, ( $5 == "" ? "-" : $5 ), ( $7 == "" ? "-" : $7 ) ) ;
	if ( handleName != "-" && ! ( whoName in namedMap ) ) { namedMap[whoName] = handleName ; namedOrder[++namedCount] = whoName ; } ;
	convCount++ ;
}
END {
	if ( ! ( authUserId in namedMap ) && authUserId != "" && personaName != "" && personaName != "-" ) { printf( "USER|%s|%s\n", authUserId, personaName ) ; } ;
	for ( namedAt = 1 ; namedAt <= namedCount ; namedAt++ ) { printf( "USER|%s|%s\n", namedOrder[namedAt], namedMap[namedOrder[namedAt]] ) ; } ;
	printf( "COUNT=%d\n", convCount ) ;
}
