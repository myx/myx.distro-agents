#!/usr/bin/env awk

# The one rule for whether an owed row addresses the member. Loaded with -f by AgentsOwedRepliesNote.awk and
# AgentsOwedRepliesPrint.awk, never run alone. The caller sets memberName= and memberId=.
#
# A row addresses the member when any of these holds, and never otherwise:
#   its own= field is `own`: a reply under the member's own post, or an inbox item the member owns;
#   its text carries [ask: ] or [inbox: ], the bookkeeping a message that asks the member is noted with;
#   its address is a direct conversation, D...;
#   its text names its account id `<@U...>`, its handle `@<memberName>`, or the tooling's `*_<memberName>_*` header.
#
# A mention by account id needs the member's id, so a member whose id no cache holds cannot be named that way:
# AgentsOwedRepliesNote says so once on stderr rather than passing the message over in silence.

function owedAddressed( rowAddress, bodyText, ownFlag,   convId ) {
	if ( ownFlag == "own" ) { return 1 ; }
	if ( index( bodyText, "[ask: " ) >= 1 || index( bodyText, "[inbox: " ) >= 1 ) { return 1 ; }
	convId = rowAddress ;
	sub( /^slack:/, "", convId ) ;
	sub( /:.*$/, "", convId ) ;
	if ( convId ~ /^D/ ) { return 1 ; }
	if ( memberId != "" && index( bodyText, "<@" memberId ">" ) > 0 ) { return 1 ; }
	if ( index( bodyText, "@" memberName ) > 0 ) { return 1 ; }
	if ( index( bodyText, "*_" memberName "_*" ) > 0 ) { return 1 ; }
	return 0 ;
}

# The time stamp of an address, which is its own last field.
function owedStamp( rowAddress,   stampText ) {
	stampText = rowAddress ;
	sub( /.*:/, "", stampText ) ;
	return stampText ;
}
