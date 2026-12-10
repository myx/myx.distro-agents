## For AgentsEventTrackPostCheck: twenty reads and verdicts of one part, enough for a post to reach Slack's block limit. Takes: partName.
BEGIN { for ( lineNo = 1 ; lineNo <= 20 ; lineNo++ ) {
	printf "2030-01-01T04:%02d:%02dZ TOOL Read path=/a/collect/part-%s-%03d.md -> ok 10B/1L 1ms\n", int( lineNo / 60 ), lineNo % 60, partName, lineNo ;
	printf "2030-01-01T04:%02d:%02dZ VERDICT item=rev-%s-%03d by=magic-tester text=\"accepted\"\n", int( lineNo / 60 ), lineNo % 60, partName, lineNo ;
} ; }
