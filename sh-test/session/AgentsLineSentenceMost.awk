#!/usr/bin/env awk
## Takes -v boundCount and a text file.
## Prints `within` where no line holds more sentences than the bound, else `over:` and the most any line holds.
{ partCount = split( $0, partList, /[.!?]( |$)/ ) ; if ( $0 == "" ) { partCount = 0 ; } ; if ( partCount > mostCount ) { mostCount = partCount ; } ; }
END { printf "%s\n", ( mostCount <= boundCount ) ? "within" : "over: " mostCount " sentences" ; }
