## Takes, with -v tabChar, sections apart by a line `=`: the stamped paths, the names the index holds, the names the head holds, the names others depend on, the git times and the file times (`<name> TAB <epoch>` each),
## then the item paths of the folder; gives `<path> TAB <in index> TAB <in head> TAB <depended on> TAB <clock epoch>` for each path that is not stamped, the clock the git time of its name, else its file time, else empty.
$0 == "=" && joinSection < 6 { joinSection++ ; next ; }
joinSection < 6 && $0 == "" { next ; }
joinSection == 0 { stampedPath[$0] = 1 ; next ; }
joinSection == 1 { indexHeld[$0] = 1 ; next ; }
joinSection == 2 { headHeld[$0] = 1 ; next ; }
joinSection == 3 { dependedName[$0] = 1 ; next ; }
joinSection == 4 || joinSection == 5 {
	split($0, timeParts, tabChar) ;
	if (!((joinSection, timeParts[1]) in itemClock)) { itemClock[joinSection, timeParts[1]] = timeParts[2] ; } ;
	next ;
}
$0 in stampedPath { next ; }
{
	itemBase = $0 ; sub(/^.*\//, "", itemBase) ;
	clockEpoch = ((4, itemBase) in itemClock) ? itemClock[4, itemBase] : (((5, itemBase) in itemClock) ? itemClock[5, itemBase] : "") ;
	print $0 tabChar ((itemBase in indexHeld) ? "true" : "false") tabChar ((itemBase in headHeld) ? "true" : "false") tabChar ((itemBase in dependedName) ? "true" : "false") tabChar clockEpoch ;
}
