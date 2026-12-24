## AgentsRigFrameId.awk -- frames on standard input, one JSON object a line, each with `"requestId":"<id>"` put after its `op`; a line that is no object passes unchanged.
## Needs -v id=<id>. It writes each line at once.
match( $0, /^\{"frameOp":"[A-Za-z_-]+"/ ) { print substr( $0, 1, RLENGTH ) ",\"requestId\":\"" id "\"" substr( $0, RLENGTH + 1 ) ; fflush() ; next }
substr( $0, 1, 1 ) == "{" { print "{\"requestId\":\"" id "\"," substr( $0, 2 ) ; fflush() ; next }
{ print ; fflush() }
