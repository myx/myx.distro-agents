#!/usr/bin/env awk

# Takes -v wantPid and the log of a control thread. Gives the lines after the last start line `... is made: pid <wantPid>,` and nothing where it holds none.
index( $0, " is made: pid " wantPid "," ) > 0 { sinceText = "" ; sinceAny = 1 ; next ; }
sinceAny { sinceText = sinceText $0 "\n" ; }
END { printf "%s", sinceText ; }
