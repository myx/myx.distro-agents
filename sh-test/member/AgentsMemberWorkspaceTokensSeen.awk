## For the member workspace checks: each token of the posts once, in the order first seen.
{ for ( fieldAt = 1 ; fieldAt <= NF ; fieldAt++ ) { if ( ! tokenSeen[$fieldAt]++ ) { printf "%s ", $fieldAt ; } ; } ; }
