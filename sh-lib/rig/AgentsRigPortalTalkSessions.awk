## AgentsRigPortalTalkSessions.awk -- the ids of the sessions a search in what was said reads, a line each. Takes the rows of AgentsToolsContactsProductSessions, then those of AgentsToolsManagerSessionRows, and TALK_ROLE in the environment.
## In the role of a product, or of several with a space between, only the sessions of these products are given.
## Use as `awk -F '\t' -f AgentsRigPortalTalkSessions.awk`.
BEGIN { talkRole = " " ENVIRON["TALK_ROLE"] " " ; isProduct = index( talkRole, " product:" ) == 1 ; }
index( $1, "SESSION: " ) == 1 {
	productTotal = split( $3, productList, "," )
	for ( productAt = 1 ; productAt <= productTotal ; productAt++ ) { if ( index( talkRole, " product:" productList[productAt] " " ) ) { productSessions[$2] ; } }
	next
}
$1 == "session" && ( ! isProduct || $2 in productSessions ) { print $2 ; }
