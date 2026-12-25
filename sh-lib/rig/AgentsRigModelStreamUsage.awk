## AgentsRigModelStreamUsage.awk -- a JSON object body on standard input, with the members of -v streamOption=<members> put first in the object. Nothing else changes.
## `streamOption` is the text of one or more members, such as `"stream_options":{"include_usage":true}`. Run with LC_ALL=C.
!optionDone && ( optionAt = index( $0, "{" ) ) > 0 {
	$0 = substr( $0, 1, optionAt - 1 ) "{" streamOption "," substr( $0, optionAt + 1 )
	optionDone = 1
}
{ print ; }
