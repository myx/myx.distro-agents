#!/usr/bin/env awk

# Takes the rows of a decisions review list, with wantPhrase set by -v. Each row reads `1. confirm: <who>, <kind>, <day>` and the row after it carries
# the decision's own text. Prints the action listed for the decision whose text holds wantPhrase, or `absent`.

/^[0-9]+\. / { actionName = $2 ; sub( /:$/, "", actionName ) ; next ; }
/^> / { if ( index( $0, wantPhrase ) > 0 ) { print actionName ; foundFlag = 1 ; exit ; } ; }

END { if ( ! foundFlag ) { printf "absent\n" ; } ; }
