#!/usr/bin/env awk

# Takes -F TAB, -v wantId and run rows `<test><TAB><run folder><TAB><rc><TAB><seconds>`. Gives one line `<runs><TAB><passes><TAB><fails>` for the rows of wantId.
$1 == wantId { runCount++ ; if ( $3 == "0" ) { passCount++ ; } else { failCount++ ; } ; }
END { printf "%d\t%d\t%d\n", runCount, passCount, failCount ; }
