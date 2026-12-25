## Takes a scan report; exits 0 where it holds nothing to work, 1 where any line is input. Blank lines, `#` lines, `(none)`, the `scope:` and `cap:` lines, the no-new notes, the zero board count and the FYI rows are not input.
/^[[:space:]]*$/ { next ; }
/^#/ { next ; }
/^\(none\)$/ { next ; }
/^scope: / { next ; }
/^cap: / { next ; }
/^\*\*NOTE:\*\* no new / { next ; }
/^Nothing new/ { next ; }
/^[0-9]+\.[0-9]+ \| [^|]*\|\[fyi: / { next ; }
/^0 open board items of / { next ; }
{ foundRow = 1 ; exit ; }
END { exit ( foundRow ? 1 : 0 ) ; }
