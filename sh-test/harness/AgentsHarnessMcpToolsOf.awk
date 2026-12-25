#!/usr/bin/env awk
## Takes one request body of the harness.
## Prints its `tools` array, from the last "tools":[ ahead of the end of the array, and nothing where the body has none.
{ bodyText = bodyText $0 ; }
END {
	## The wire now writes `tools` first and `messages` after it (a stable prefix for the provider cache), so the
	## array ends where `],"messages":[` begins; the older order, `tools` right before `tool_choice`, still reads.
	endPos = index( bodyText, "}],\"messages\":[" )
	if ( endPos ) endPos++
	else endPos = index( bodyText, "],\"tool_choice\":" )
	if ( !endPos ) exit
	headText = substr( bodyText, 1, endPos )
	startPos = 0
	while ( ( foundPos = index( substr( headText, startPos + 1 ), "\"tools\":[" ) ) > 0 ) startPos = startPos + foundPos
	if ( startPos ) print substr( headText, startPos )
}
