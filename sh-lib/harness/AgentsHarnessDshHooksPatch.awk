#!/usr/bin/env awk

# Takes the home patch of the DeepSeek Harness app, with -v beginText and -v endText (the first and last line of the managed block) and -v blockPath (the file that holds the new block).
# Gives the patch with the managed block replaced by the new one, or with the new block added at the end where the patch holds none.
$0 == beginText { while ( ( getline rowText < blockPath ) > 0 ) print rowText ; close( blockPath ) ; wroteFlag = 1 ; inBlock = 1 ; next ; }
$0 == endText { inBlock = 0 ; next ; }
inBlock { next ; }
{ print ; }
END { if ( ! wroteFlag ) { while ( ( getline rowText < blockPath ) > 0 ) print rowText ; close( blockPath ) ; } ; }
