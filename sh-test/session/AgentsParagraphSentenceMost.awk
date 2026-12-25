#!/usr/bin/env awk
## Takes -v boundCount and a text file.
## Prints `within` where no run of prose lines holds more sentences than the bound, else `over:` and the most any run holds.
/^- / { if ( runCount > mostCount ) { mostCount = runCount ; } ; runCount = 0 ; next ; }
$0 == "" { if ( runCount > mostCount ) { mostCount = runCount ; } ; runCount = 0 ; next ; }
/^#/ { if ( runCount > mostCount ) { mostCount = runCount ; } ; runCount = 0 ; next ; }
/^\{\{[a-z-]+\}\}$/ { if ( runCount > mostCount ) { mostCount = runCount ; } ; runCount = 0 ; next ; }
{ runCount = runCount + split( $0, partList, /[.!?]( |$)/ ) ; }
END { if ( runCount > mostCount ) { mostCount = runCount ; } ; printf "%s\n", ( mostCount <= boundCount ) ? "within" : "over: " mostCount " sentences" ; }
