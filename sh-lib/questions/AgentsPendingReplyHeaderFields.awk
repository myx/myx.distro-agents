#!/usr/bin/env awk
## Takes one pending-reply record as its file.
## Prints each header field as `<field> TAB <value>`, then `first TAB <line>` for the first line of the body that is no heading.
$0 == "---" { dashCount++ ; if ( dashCount == 2 ) { inBody = 1 ; } next ; }
dashCount == 1 {
	colonAt = index($0, ": ") ;
	if ( colonAt > 1 ) { printf "%s\t%s\n", substr($0, 1, colonAt - 1), substr($0, colonAt + 2) ; }
	next ;
}
inBody && ! firstSeen && $0 !~ /^#/ && $0 !~ /^[ \t]*$/ { printf "first\t%s\n", $0 ; firstSeen = 1 ; }
