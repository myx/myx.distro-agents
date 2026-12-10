#!/usr/bin/env awk
## Takes the records of open asks; prints a line a record: host, address-to, session-id and asked-at as the ISO reader takes
## it, tab separated, `-` where the header has none.
function factsOut() {
	if (factsAt ~ /^[0-9][0-9][0-9][0-9]-[01][0-9]-[0-3][0-9] [0-2][0-9]:[0-5][0-9] [-+][0-9][0-9][0-9][0-9]$/) factsAt = substr(factsAt, 1, 10) "T" substr(factsAt, 12, 5) ":00" substr(factsAt, 18) ;
	else factsAt = "-" ;
	printf "%s\t%s\t%s\t%s\n", factsHost, factsTo, factsAsker, factsAt ;
}
FNR == 1 { if (NR > 1) factsOut() ; factsDashes = 0 ; factsHost = "-" ; factsTo = "-" ; factsAsker = "-" ; factsAt = "-" ; }
$0 == "---" { factsDashes++ ; next ; }
factsDashes != 1 { next ; }
index($0, "host: ") == 1 { factsHost = substr($0, 7) ; gsub(/[ \t]/, "_", factsHost) ; next ; }
index($0, "address-to: ") == 1 { factsTo = substr($0, 13) ; gsub(/[ \t]/, "_", factsTo) ; next ; }
index($0, "session-id: ") == 1 { factsAsker = substr($0, 13) ; gsub(/[ \t]/, "_", factsAsker) ; next ; }
index($0, "asked-at: ") == 1 { factsAt = substr($0, 11) ; next ; }
END { if (NR > 0) factsOut() ; }
