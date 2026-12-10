#!/usr/bin/env awk

# Takes a failed start's output. Prints the first ERROR line and the four after it, as one line of at most 600 characters.

/ERROR/ && ! errorAt { errorAt = NR ; }
errorAt && NR <= errorAt + 4 { whyText = whyText $0 " " ; }

END {
	gsub( / +/, " ", whyText ) ;
	printf "%s", substr( whyText, 1, 600 ) ;
}
