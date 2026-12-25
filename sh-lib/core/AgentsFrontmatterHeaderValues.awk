#!/usr/bin/env awk
# The first line of each named key in a file's first frontmatter block, one value a line in the order the keys
# are named, an empty line for a key the block does not carry. `-v keys=` takes the keys, space separated.
# The one reader of a frontmatter header value: AgentsToolsSessionStoreSessionRunHeadersInto (session/AgentsTools.SessionStore.decl.include)
# and AgentsToolsBoardStatesItemHeadersInto (board/AgentsTools.BoardStates.decl.include) both run this file, and neither
# carries a program of its own. Run it under LC_ALL=C, as they do.
BEGIN { fmCount = split( fmKeys, fmKey, " " ) ; }
$0 == "---" { if ( ++fmFence > 1 ) exit ; next ; }
fmFence == 1 { for ( fmAt = 1 ; fmAt <= fmCount ; fmAt++ ) if ( !( fmAt in fmValue ) && index( $0, fmKey[fmAt] ": " ) == 1 ) fmValue[fmAt] = substr( $0, length( fmKey[fmAt] ) + 3 ) ; }
END { for ( fmAt = 1 ; fmAt <= fmCount ; fmAt++ ) print fmValue[fmAt] ; }
