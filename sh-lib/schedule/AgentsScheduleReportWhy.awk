#!/usr/bin/env awk

# Takes a start's whole output, with -v capBytes and -v mode: lock prints the line saying the routine already runs;
# error prints the first line-head ERROR and the four after it; last prints the last line. Each is capped at capBytes
# without splitting a UTF-8 character, and says when it cut. Run under LC_ALL=C.

function capSay( capText,    contFirst, contLast, totalBytes, keptBytes, afterByte ) {
	contFirst = sprintf( "%c", 128 ) ; contLast = sprintf( "%c", 191 ) ;
	totalBytes = length( capText ) ;
	if ( totalBytes <= capBytes ) { print capText ; return ; } ;
	keptBytes = capBytes ;
	afterByte = substr( capText, keptBytes + 1, 1 ) ;
	while ( keptBytes > 0 && afterByte >= contFirst && afterByte <= contLast ) { keptBytes-- ; afterByte = substr( capText, keptBytes + 1, 1 ) ; } ;
	printf "%s[truncated: %d of %d bytes]\n", substr( capText, 1, keptBytes ), keptBytes, totalBytes ;
}

reportMode == "lock" && index( $0, "the routine is already running" ) && ! capDone++ { capSay( $0 ) ; }

## The error line is anchored at the line head, so a marker quoted mid-line is not taken.
reportMode == "error" && /^([A-Za-z0-9_.-]+: )*(⛔ )?ERROR:/ && ! errorAt { errorAt = NR ; }
reportMode == "error" && errorAt && NR <= errorAt + 4 && $0 != "" { whyText = whyText $0 " " ; }

reportMode == "last" && NF { lastLine = $0 ; }

END {
	if ( reportMode == "error" ) { capSay( whyText ) ; } ;
	if ( reportMode == "last" ) { capSay( lastLine ) ; } ;
}
