#!/usr/bin/env awk

# Takes -v epochNow and lines `<name>=<value>`. Gives `on` where a value is `on`, or is `until <epoch>` with an epoch after epochNow. Gives nothing else.
{ leftValue = $0 ; sub( /^[^=]*=/, "", leftValue ) ; }
leftValue == "on" { overActive = 1 ; exit ; }
leftValue ~ /^until [0-9]+$/ { leftEnd = leftValue ; sub( /^until /, "", leftEnd ) ; if ( leftEnd > epochNow ) { overActive = 1 ; exit ; } ; }
END { if ( overActive ) { print "on" ; } ; }
