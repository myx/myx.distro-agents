#!/usr/bin/env awk

# Takes the tail of a session chat file (AgentsTools.SessionChat.decl.include). Gives `<speaker>: <text>` of its last block, the text its first
# line that is not blank; nothing where the tail holds no block header.
/^20[0-9][0-9]-[0-9][0-9]-[0-9][0-9]T[0-9:]+Z / { whoName = $2 ; lastText = $0 ; sub( /^.*-> [^ ]*: */, "", lastText ) ; hasBlock = 1 ; next ; }
hasBlock && lastText == "" && $0 != "" { lastText = $0 ; }
END { if ( hasBlock ) { print whoName ": " lastText ; } }
