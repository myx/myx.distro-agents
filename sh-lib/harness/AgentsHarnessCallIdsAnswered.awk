#!/usr/bin/env awk

# Takes one result record. Gives the id of each `"tool_call_id":"<id>"` or `"tool_use_id":"<id>"` it holds, a line each.
{ while ( match( $0, /"(tool_call_id|tool_use_id)":"[^"]+"/ ) ) { matchText = substr( $0, RSTART, RLENGTH ) ; sub( /^"[a-z_]+":"/, "", matchText ) ; sub( /"$/, "", matchText ) ; printf "%s\n", matchText ; $0 = substr( $0, RSTART + RLENGTH ) ; } ; }
