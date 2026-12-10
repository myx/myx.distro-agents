## The rows of the digest: how many subjects hold another number of lines than their row says, and lines under another subject. Takes the TAB rows; prints the count.
$1 == "subject" { if ( subjectName != "" && saidCount != seenCount ) badCount++ ; subjectName = $2 ; saidCount = $3 ; seenCount = 0 ; next ; }
$1 == "line" { if ( $2 != subjectName ) badCount++ ; seenCount++ ; }
END { if ( saidCount != seenCount ) badCount++ ; print badCount + 0 ; }
