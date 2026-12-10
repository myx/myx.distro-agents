## The asker-live value of one block of a pending-reply listing. Takes the listing, with `-v wantHead=<its PENDING-REPLY: line>`; prints it, or `absent`.
$0 == wantHead { inBlock = 1 ; next ; }
inBlock && index( $0, "PENDING-REPLY: " ) == 1 { exit ; }
inBlock && index( $0, "asker-live: " ) == 1 { print substr( $0, 13 ) ; lineFound = 1 ; exit ; }
END { if ( ! lineFound ) print "absent" ; }
