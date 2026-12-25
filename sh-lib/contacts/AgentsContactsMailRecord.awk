#!/usr/bin/env awk
# Takes the rows of the kept Slack index, TAB-separated, and -v wantMail.
# Gives the contact id (field 7) of the first row whose e-mail list (field 6) holds wantMail, case ignored, and nothing where none does.
BEGIN { wantMail = tolower( wantMail ) ; }
{
	mailCount = split( $6, mailList, /, */ ) ;
	for ( mailAt = 1 ; mailAt <= mailCount ; mailAt++ ) { if ( tolower( mailList[mailAt] ) == wantMail ) { print $7 ; exit ; } ; }
}
