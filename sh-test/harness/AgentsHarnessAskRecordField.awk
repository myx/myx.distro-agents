## For the checks of the asking tools: one frontmatter field of a pending record.
## Takes: wantKey, then the record. Gives: the field's value, or "none".
$0 == "---" { if ( ++fenceCount == 2 ) { exit ; } next ; }
fenceCount == 1 && index($0, wantKey ": ") == 1 { print substr($0, length(wantKey) + 3) ; fieldSeen = 1 ; exit ; }
END { if ( ! fieldSeen ) { print "none" ; } ; }
