#!/usr/bin/env awk

# Takes a failed filing's output. Prints its first ERROR line, else its last line, at most 300 characters.

/ERROR/ && errorLine == "" { errorLine = $0 ; }
NF { lastLine = $0 ; }

END {
	whyText = errorLine != "" ? errorLine : lastLine ;
	print substr( whyText != "" ? whyText : "it printed nothing", 1, 300 ) ;
}
