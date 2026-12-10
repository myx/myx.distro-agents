#!/usr/bin/env awk

# A Decisions text as one line: the lines of stdin joined by a space, trimmed, and cut at <maxBytes> bytes with `...` appended,
# never splitting a UTF-8 character. Loaded after the shared cut:
#   LC_ALL=C awk -v maxBytes=<bytes> -f sh-lib/core/AgentsProgressLineSafe.awk -f sh-lib/board/AgentsDecisionsOneLine.awk
# MUST run under LC_ALL=C, as progressLineSafe() does.

{ joinedText = joinedText ( NR > 1 ? " " : "" ) $0 ; }
END {
	sub( /^ +/, "", joinedText ) ;
	sub( / +$/, "", joinedText ) ;
	if ( length( joinedText ) > maxBytes ) { joinedText = progressLineSafe( joinedText, maxBytes - 3 ) ; }
	print joinedText ;
}
