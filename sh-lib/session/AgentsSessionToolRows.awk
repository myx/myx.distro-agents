# AgentsSessionToolRows.awk -- the tool rows of a log tail, then `\037<lines>`, the count the caller advances its line counter by: a
# tool call, a tool result, and the third line class the poller keeps. Every line break here falls right after a binary operator and
# right before a real token: One-true-awk 20200816, this fleet's floor, hard-fails to parse the other shapes.
{ lineCount++ ; }
index( $0, "  -> tool: " ) == 1 ||
	index( $0, "  <- tool result" ) == 1 ||
	( substr( $0, 1, 3 ) == "   " && substr( $0, 4, 1 ) != " " &&
	  substr( $0, 4, 4 ) != "🧠" ) { print ; }
END { printf "\037%d\n", lineCount + 0 ; }
