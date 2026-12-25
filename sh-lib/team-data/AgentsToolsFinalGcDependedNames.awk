#!/usr/bin/env awk
# Prints each blocked-by/spawned-by dependency basename named in a board item's own frontmatter.
# stdin: one board item path a line, never as operands: a board holds more names than one command line takes.
{
	itemPath = $0 ; fmDepth = 0 ;
	while ((getline itemLine < itemPath) > 0) {
		if (itemLine == "---") { fmDepth++ ; if (fmDepth >= 2) { break ; } ; continue ; } ;
		if (fmDepth != 1) { continue ; } ;
		if (itemLine !~ /^blocked-by: |^spawned-by: /) { continue ; } ;
		depValue = itemLine ;
		sub(/^blocked-by: |^spawned-by: /, "", depValue) ;
		sub(/^\[/, "", depValue) ;
		sub(/\]$/, "", depValue) ;
		depCount = split(depValue, depParts, ",") ;
		for (depAt = 1 ; depAt <= depCount ; depAt++) {
			depName = depParts[depAt] ;
			gsub(/^[ \t]+|[ \t]+$/, "", depName) ;
			if (depName == "") { continue ; }
			if (depName !~ /\.md$/) { depName = depName ".md" ; }
			print depName ;
		}
	} ;
	close(itemPath) ;
}
