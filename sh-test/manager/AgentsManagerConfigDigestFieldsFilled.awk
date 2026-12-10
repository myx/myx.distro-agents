## The rows of the digest: how many hold a state that is none of the four, or a field that is empty or has a space. Takes the TAB rows; prints the count.
$1 == "line" && $5 != "set" && $5 != "missing" && $5 != "secret-set" && $5 != "secret-missing" { badCount++ ; }
{ for ( fieldAt = 1 ; fieldAt <= NF ; fieldAt++ ) if ( $fieldAt == "" || $fieldAt ~ / / ) badCount++ ; }
END { print badCount + 0 ; }
