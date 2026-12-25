## Takes with awk -F TAB first the weights (`<workspace> TAB <member or *> TAB <count>`; standard input is the second, named `-`), then the candidate rows of one member (`<workspace> TAB <link kind> TAB <folder>`),
## with -v memberName; gives `<workspace> TAB <folder>` of the one that holds the home: the heaviest in declares, a source-declared row only where nothing is installed, a source link before another kind on a tie.
FILENAME == ARGV[1] { if ( NF >= 3 && ( $2 == memberName || $2 == "*" ) ) weightMap[$1] += $3 ; next ; }
NF >= 3 { rowCount++ ; workspaceMap[rowCount] = $1 ; kindMap[rowCount] = $2 ; dirMap[rowCount] = $3 ; if ( $2 != "source-declared" ) installedFlag++ ; }
END {
	bestWeight = -1
	for ( rowIndex = 1 ; rowIndex <= rowCount ; rowIndex++ ) if ( !( installedFlag && kindMap[rowIndex] == "source-declared" ) && weightMap[workspaceMap[rowIndex]] + 0 > bestWeight ) bestWeight = weightMap[workspaceMap[rowIndex]] + 0
	for ( rowIndex = 1 ; rowIndex <= rowCount ; rowIndex++ ) {
		if ( installedFlag && kindMap[rowIndex] == "source-declared" ) continue
		if ( weightMap[workspaceMap[rowIndex]] + 0 != bestWeight ) continue
		if ( !pickIndex || ( kindMap[rowIndex] == "source-symlink" && kindMap[pickIndex] != "source-symlink" ) ) pickIndex = rowIndex
	}
	if ( pickIndex ) print workspaceMap[pickIndex] "\t" dirMap[pickIndex]
}
