## Takes, with -v tabChar, sections apart by a line `=`: the names the index holds, the names the head holds, the item paths, then the epoch of each path in the same order; gives `<path> TAB <in index> TAB <in head> TAB <epoch>`
## a line for each path, the two flags `true` or `false` by the path's own name. Empty lines of the first two sections are skipped.
$0 == "=" { joinSection++ ; next ; }
joinSection < 2 && $0 == "" { next ; }
joinSection == 0 { indexHeld[$0] = 1 ; next ; }
joinSection == 1 { headHeld[$0] = 1 ; next ; }
joinSection == 2 { pathAt[++pathCount] = $0 ; next ; }
{ epochAt[++epochCount] = $0 ; }
END {
	for (joinAt = 1 ; joinAt <= pathCount ; joinAt++) {
		itemBase = pathAt[joinAt] ; sub(/^.*\//, "", itemBase) ;
		print pathAt[joinAt] tabChar ((itemBase in indexHeld) ? "true" : "false") tabChar ((itemBase in headHeld) ? "true" : "false") tabChar epochAt[joinAt] ;
	} ;
}
