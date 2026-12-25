#!/usr/bin/env awk

# Takes -v dirPath and the blocks of Trello notifications, each opening with `## trello-notification <id>`. Gives each block with a plain id in `<dirPath>/<id>.block`, and the ids, oldest first, in `<dirPath>/ids`.
/^## trello-notification / { if ( filePath != "" ) { close( filePath ) ; } blockId = $3 ; if ( blockId !~ /^[A-Za-z0-9]+$/ ) { filePath = "" ; next ; } filePath = dirPath "/" blockId ".block" ; print blockId >> ( dirPath "/ids" ) ; }
filePath != "" { print > filePath ; }
END { if ( filePath != "" ) { close( filePath ) ; } ; }
