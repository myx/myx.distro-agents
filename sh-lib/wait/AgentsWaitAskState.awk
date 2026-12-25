#!/usr/bin/env awk

# Takes the front matter of an ask record. Gives its `status:` value, followed by `+follow` where a non-empty `follow-floor:` is set.
NR > 1 && $0 == "---" { exit ; }
index( $0, "status: " ) == 1 { askStatus = substr( $0, 9 ) ; }
index( $0, "follow-floor: " ) == 1 && length( $0 ) > 14 { askFollow = "+follow" ; }
END { print askStatus askFollow ; }
