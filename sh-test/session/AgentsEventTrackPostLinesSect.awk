## For AgentsEventTrackPostCheck: 200 reads of one member.
BEGIN { for ( lineNo = 1 ; lineNo <= 200 ; lineNo++ ) { printf "2030-01-01T01:%02d:%02dZ TOOL Read path=/a/long/enough/path/file-number-%03d.md -> ok 10B/1L 1ms\n", int( lineNo / 60 ), lineNo % 60, lineNo ; } ; }
