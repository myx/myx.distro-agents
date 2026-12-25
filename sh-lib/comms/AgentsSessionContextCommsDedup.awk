## One copy of each item block: takes the blocks of AgentsSessionContextCommsItems.awk, and prints the first block of each `## ` heading line.
/^## / { SessionContextCommsDedupDropping = ( $0 in headSeen ) ; headSeen[$0] = 1 ; }
!SessionContextCommsDedupDropping { print ; }
