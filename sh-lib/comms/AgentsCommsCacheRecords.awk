## Takes a fresh read, run after AgentsCommsMonthOf.awk; gives one row `<month> TAB <ts> TAB <line>` a message, its
## continuation lines joined by \037; the `## target=` head is left out.
NR == 1 && /^## target=/ { next ; }
/^[0-9]+\.[0-9]+ \| / { if ( oneRecord != "" ) { print oneRecord ; } ; split( $0, headWords, " " ) ; oneRecord = monthOf( headWords[1] + 0 ) "\t" headWords[1] "\t" $0 ; next ; }
oneRecord != "" { oneRecord = oneRecord "\037" $0 ; }
END { if ( oneRecord != "" ) { print oneRecord ; } ; }
