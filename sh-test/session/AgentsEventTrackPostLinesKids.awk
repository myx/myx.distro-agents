## For AgentsEventTrackPostCheck: 1000 reads of one member.
BEGIN { for ( lineNo = 1 ; lineNo <= 1000 ; lineNo++ ) { printf "2030-01-01T%02d:%02d:%02dZ TOOL Read path=/a/long/enough/path/file-number-%04d.md -> ok 10B/1L 1ms\n", 2 + int( lineNo / 3600 ), int( lineNo / 60 ) % 60, lineNo % 60, lineNo ; } ; }
