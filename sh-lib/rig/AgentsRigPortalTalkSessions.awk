## AgentsRigPortalTalkSessions.awk -- the ids of the sessions a search in what was said reads, a line each. Takes the rows of AgentsToolsContactsProductSessions, then those of AgentsToolsManagerSessionRows, and TALK_ROLE in the environment.
## In the role of a product only the sessions its rows name are given.
## Use as `awk -F '\t' -f AgentsRigPortalTalkSessions.awk`.
BEGIN { isProduct = index( ENVIRON["TALK_ROLE"], "product:" ) == 1 ; }
index( $1, "SESSION: " ) == 1 { productSessions[$2] ; next ; }
$1 == "session" && ( ! isProduct || $2 in productSessions ) { print $2 ; }
