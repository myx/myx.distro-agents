#!/usr/bin/env awk

# Takes -F TAB, -v wantId and run rows `<test><TAB><run folder><TAB><rc><TAB><seconds>`. Gives `run<TAB><test><TAB><run folder><TAB>PASS or FAIL<TAB><seconds>` for the first three rows of wantId.
$1 == wantId && shownCount < 3 { shownCount++ ; printf "run\t%s\t%s\t%s\t%s\n", $1, $2, ( $3 == "0" ? "PASS" : "FAIL" ), $4 ; }
