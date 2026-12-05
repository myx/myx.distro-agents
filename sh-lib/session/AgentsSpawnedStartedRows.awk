# AgentsSpawnedStartedRows.awk -- one row a file whose first frontmatter block holds `status: spawn-started`: the file name alone,
# read past its first block and never the whole record. The same filter serves the started index's list and a folder's own records.
FNR == 1 { fence = 0 ; }
$0 == "---" { if ( ++fence > 1 ) nextfile ; next ; }
fence == 1 && index( $0, "status: " ) == 1 { if ( substr( $0, 9 ) == "spawn-started" ) print FILENAME ; nextfile ; }
