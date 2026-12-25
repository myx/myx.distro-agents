## Takes kept stdout rows; -F tab, -v wantKind=<row kind>, -v wantFields=<count>. Gives `rows:<n>` or `none:<n>`: whether any row of
## that kind was read, and how many of them have another count of fields.
$1 == wantKind { rowCount++ ; if ( NF != wantFields ) { badCount++ ; } ; }
END { printf "%s:%s", ( rowCount > 0 ? "rows" : "none" ), badCount + 0 ; }
