## Takes the send log, TAB-separated; -v logFrom=<rows to skip>. Gives `<n>:<m>`, the later rows sent as text and the later rows failed.
NR > logFrom && $6 == "ok" && index( $7, "posted as text" ) > 0 { matchCount++ ; }
NR > logFrom && $6 == "failed" { failedCount++ ; }
END { print matchCount + 0 ":" failedCount + 0 ; }
