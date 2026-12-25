## Takes the scan's list rows with TAB fields (awk -F'\t'): field 1 the source path, 2 its ref, 4 the caption of a section, empty for the lines
## ahead of the first heading. Gives one row a source, in the order read: path, ref, 1 where those lines answer else 0, the captions that answer joined by \037.
!seenPath[$1]++ { pathOrder[++pathCount] = $1 ; pathRef[$1] = $2 ; }
$4 == "" { pathPre[$1] = 1 ; next ; }
!seenCaption[$1, $4]++ { pathCaps[$1] = pathCaps[$1] ( pathCaps[$1] == "" ? "" : "\037" ) $4 ; }
END {
	for ( pathAt = 1 ; pathAt <= pathCount ; pathAt++ ) {
		pathName = pathOrder[pathAt] ;
		printf "%s\t%s\t%d\t%s\n", pathName, pathRef[pathName], ( pathName in pathPre ), pathCaps[pathName] ;
	}
}
