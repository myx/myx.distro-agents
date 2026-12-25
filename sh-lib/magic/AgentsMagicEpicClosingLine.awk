## Takes one epic file, -v spanFirst, spanLast and idText; gives the one line a closed feature holds in `## Done`: the first line under its `Goal:` label, with the first
## line under its `Tests:` label after ` Check: `; else the last line of the span that is neither blank nor a `Status:` line, its `**Settled <date> (<owner>).** ` stamp
## taken off; else the line the span opens on, the id taken off it.
NR < spanFirst || NR > spanLast { next ; }
NR == spanFirst { titleText = $0 ; sub( /^#+ /, "", titleText ) ; if ( index( titleText, idText " " ) == 1 ) titleText = substr( titleText, length( idText ) + 2 ) ; sub( /^[-:] /, "", titleText ) ; next ; }
$0 ~ /^Status: / { next ; }
## A feature in the labelled form says what holds under its `Goal:` label, and the check that proves it under `Tests:`: the first line
## under each, where its last line is its rank.
goalNext && NF { goalText = $0 ; goalNext = 0 ; }
testsNext && NF { testsText = $0 ; testsNext = 0 ; }
$0 == "Goal:" { goalNext = ( goalText == "" ) ; next ; }
$0 == "Tests:" { testsNext = ( testsText == "" ) ; next ; }
NF { heldText = $0 ; sub( /^[[:space:]]*\*\*Settled [^*]*\*\*[[:space:]]*/, "", heldText ) ; }
END { print ( goalText != "" ? goalText ( testsText != "" ? " Check: " testsText : "" ) : ( heldText != "" ? heldText : titleText ) ) ; }
