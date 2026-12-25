#!/usr/bin/env awk
## Takes -v dirName, -v stemName, -v fileCount and -v stampText.
## Writes fileCount pairs of notes into dirName: one of each pair carries a processed-at stamp of stampText and one carries none, each named from stemName.
BEGIN {
	for ( fileNo = 1 ; fileNo <= fileCount ; fileNo++ ) {
		stampedPath = dirName "/" stemName "-s" fileNo ".md" ; printf "---\ntype: note\nprocessed-at: %s\n---\n\nold\n", stampText > stampedPath ; close( stampedPath ) ;
		plainPath = dirName "/" stemName "-u" fileNo ".md" ; printf "---\ntype: note\n---\n\nold\n" > plainPath ; close( plainPath ) ;
	} ;
}
