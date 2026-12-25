#!/usr/bin/env awk
## Takes one pending-reply record as its file.
## Prints the first line of text under `# Question asked` that is no heading.
$0 == "---" { dashCount++ ; next ; }
dashCount < 2 { next ; }
$0 == "# Question asked" { inQuestion = 1 ; next ; }
inQuestion && /^#/ { next ; }
inQuestion && /[^[:space:]]/ { print ; exit ; }
