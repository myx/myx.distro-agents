#!/usr/bin/env awk
# Takes organisation records as files and -v wantDomain, in lower case.
# Gives the organisation-id of the first record whose `domain:` list holds wantDomain, and nothing where none does.
FNR == 1 { orgId = "" ; }
/^organisation-id: / { orgId = substr( $0, 18 ) ; }
/^domain: / {
	partCount = split( tolower( substr( $0, 9 ) ), partList, /[ ,]+/ ) ;
	for ( partAt = 1 ; partAt <= partCount ; partAt++ ) { if ( partList[partAt] == wantDomain && orgId != "" ) { print orgId ; exit ; } ; }
}
