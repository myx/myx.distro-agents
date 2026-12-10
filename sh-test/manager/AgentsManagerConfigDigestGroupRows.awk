## The rows in full: whether every line stands under the row of its own group and that row counts them. Takes the TAB rows; prints `groups|few:<bad>`.
$1 == "subject" { if ( saidCount != seenCount ) badCount++ ; saidCount = 0 ; seenCount = 0 ; groupNow = "" ; next ; }
$1 == "group" { if ( saidCount != seenCount ) badCount++ ; groupCount++ ; groupSubject = $2 ; groupNow = $3 ; saidCount = $4 ; seenCount = 0 ; next ; }
$1 == "line" { if ( $2 != groupSubject || $3 != groupNow ) badCount++ ; seenCount++ ; }
END { if ( saidCount != seenCount ) badCount++ ; print ( groupCount > 10 ? "groups" : "few" ) ":" badCount + 0 ; }
