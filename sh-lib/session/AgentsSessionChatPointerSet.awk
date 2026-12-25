#!/usr/bin/env awk

# Takes -v wantKey, -v newValue, -v onlyForward and a pointers file of `<key><TAB><value>` rows. Gives the file with the row of wantKey set to newValue,
# added where it has none. With onlyForward `max`, a row whose number is already above newValue stays as it is.
$1 == wantKey { hasKey = 1 ; if ( onlyForward == "max" && ( $2 + 0 ) > ( newValue + 0 ) ) { print ; } else { print wantKey, newValue ; } next ; }
{ print ; }
END { if ( ! hasKey ) { print wantKey, newValue ; } ; }
