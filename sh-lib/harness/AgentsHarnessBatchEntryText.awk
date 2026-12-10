## The result of one entry of a BatchTools call served as text. Takes that text, with `-v wantEntry=<number from 1>`; prints the entry's
## lines where its head says ok, and nothing where it does not.
/^BATCH-ENTRY: / { inEntry = ( $2 == wantEntry && $4 == "ok" ) ; next ; }
/^BATCH-RESULT: / { inEntry = 0 ; }
inEntry
