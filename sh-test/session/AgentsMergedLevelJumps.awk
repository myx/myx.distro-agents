#!/usr/bin/env awk

# Takes a merged Markdown text. Prints a line `<heading> at <level> after <level>` for each heading that sits more than one level below the heading above it.

/^#+ / {
	levelCount = 0 ;
	headText = $0 ;
	while ( substr( headText, levelCount + 1, 1 ) == "#" ) { levelCount++ ; }
	if ( prevLevel > 0 && levelCount > prevLevel + 1 ) { printf "%s at %d after %d\n", $0, levelCount, prevLevel ; }
	prevLevel = levelCount ;
}
