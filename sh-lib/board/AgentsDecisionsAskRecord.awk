#!/usr/bin/env awk

# Takes an ask record. Prints its front matter as `<key> TAB <value>`, then `first` TAB its question line.

$0 == "---" { dashCount++ ; next ; }
dashCount == 1 { colonAt = index($0, ": ") ; if ( colonAt > 1 ) { printf "%s\t%s\n", substr($0, 1, colonAt - 1), substr($0, colonAt + 2) ; } next ; }
## The About group of an ask to the human-owner opens its body: the question is the first line after it.
dashCount >= 2 && aboutGroup { if ( $0 ~ /^[ \t]*$/ ) { aboutGroup = 0 ; } next ; }
dashCount >= 2 && $0 == "**📌 About**" { aboutGroup = 1 ; next ; }
dashCount >= 2 && $0 !~ /^#/ && $0 !~ /^[ \t]*$/ { printf "first\t%s\n", $0 ; exit ; }
