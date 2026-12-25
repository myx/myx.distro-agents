#!/usr/bin/env awk

# Takes -v wantIds (spawn ids, space-separated), -v skipStem and board item files. Gives exit 0 where the frontmatter of an item other than skipStem.md holds a `spawn-id:` in wantIds, else exit 1. Prints nothing.
BEGIN { idCount = split( wantIds, idParts, " " ) ; for ( idIndex = 1 ; idIndex <= idCount ; idIndex++ ) { idSet[idParts[idIndex]] = 1 ; } ; }
FNR == 1 { fmCount = 0 ; fileBase = FILENAME ; sub( /^.*\//, "", fileBase ) ; skipFile = ( fileBase == skipStem ".md" ) ; }
skipFile { next ; }
$0 == "---" { fmCount++ ; next ; }
fmCount == 1 && index( $0, "spawn-id: " ) == 1 && ( substr( $0, 11 ) in idSet ) { foundFlag = 1 ; exit ; }
END { exit ( foundFlag ? 0 : 1 ) ; }
