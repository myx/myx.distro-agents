#!/usr/bin/env awk

# Takes -v fieldKey and one pending-reply record as its file. Gives the value of that header field in its frontmatter, and nothing where it holds none.
$0 == "---" { dashCount++ ; if ( dashCount == 2 ) { exit ; } ; next ; }
dashCount == 1 && index($0, fieldKey ": ") == 1 { print substr($0, length(fieldKey) + 3) ; exit ; }
