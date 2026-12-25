#!/usr/bin/env awk
## Takes a spawn brief file.
## Prints `ok` where the closing line of the brief block is followed by one blank line and then a line of content, else `bad`.
$0 == "When done, hand back and Wait until dismissed." { baseLine = NR ; next ; }
baseLine && NR == baseLine + 1 { blankFlag = ( $0 == "" ) ; next ; }
baseLine && NR == baseLine + 2 { print ( blankFlag && $0 != "" ) ? "ok" : "bad" ; exit ; }
