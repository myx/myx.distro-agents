#!/usr/bin/env awk

# Takes -v recheckText and lines. Gives the lines with the `recheck-date: ` line replaced by recheckText, or with recheckText added at the end where there is none.
/^recheck-date: / { print recheckText ; doneFlag = 1 ; next ; }
{ print ; }
END { if ( ! doneFlag ) { print recheckText ; } ; }
