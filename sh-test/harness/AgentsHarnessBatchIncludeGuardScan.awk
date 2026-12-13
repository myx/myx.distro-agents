## AgentsHarnessBatchIncludeGuardScan.awk -- reads the shell files named on the command line and, for each call into the
## CheckList store family, says whether the scope that calls it has loaded the family's include. Takes the files as
## operands and the include's path in FAMILY_PATH. Gives `violation` for a call with no guarded load in its scope,
## `note` for a call no function encloses in a file that defines none (a body the caller sources, so it carries its
## caller's scope, which no load inside it can be seen from here), and one `SCAN` line of the counts. The family is the
## set of functions the include defines, so a function added to it is covered without being named here. Exit 2 with a
## `SCAN-FAILED` line when the include cannot be read or defines no function: a rig fault, never a clean subject.
## A load is read as serving the rest of its scope, so a conditional load that its own branch skipped is not seen.
function tabDepth( lineText,    tabCount ) {
	tabCount = 0
	while ( substr( lineText, tabCount + 1, 1 ) == "\t" ) tabCount++
	return tabCount
}
BEGIN {
	if ( FAMILY_PATH == "" ) { print "SCAN-FAILED\tFAMILY_PATH is empty, so no family is known" ; scanFailed = 1 ; exit 2 ; }
	while ( ( getline familyLine < FAMILY_PATH ) > 0 ) {
		if ( familyLine ~ /^[A-Za-z_][A-Za-z0-9_]*\(\)\{/ ) {
			familyName = familyLine
			sub( /\(\).*/, "", familyName )
			familyOf[familyName] = 1
			familyCount++
			familyRe = familyRe ( familyCount > 1 ? "|" : "" ) familyName
		}
	}
	close( FAMILY_PATH )
	if ( familyCount == 0 ) { printf "SCAN-FAILED\t%s defines no function\n", FAMILY_PATH ; scanFailed = 1 ; exit 2 ; }
	familyRe = "(^|[^A-Za-z0-9_])(" familyRe ")[ (]"
	scopeName = "file" ; guardDepth = -1
}
FNR == 1 { scopeName = "file" ; guardDepth = -1 ; fileCount++ ; }
{
	if ( $0 ~ /^[ \t]*#/ || $0 ~ /^[ \t]*$/ ) next
	if ( FILENAME == FAMILY_PATH ) next
	lineDepth = tabDepth( $0 )
	if ( $0 ~ /^[A-Za-z_][A-Za-z0-9_]*\(\)\{/ ) {
		scopeName = $0
		sub( /\(\).*/, "", scopeName )
		guardDepth = -1
		scopeCount++
		fileFunctions[FILENAME]++
	} else if ( lineDepth == 0 ) { scopeName = "file" ; guardDepth = -1 ; }
	if ( guardDepth >= 0 && lineDepth < guardDepth ) guardDepth = -1
	## A guarded load serves the code it stands in, and ends at that function's own end.
	if ( index( $0, "AgentsHarnessBatch.decl.include" ) > 0 ) { guardDepth = lineDepth ; guardCount++ ; next ; }
	if ( ! match( $0, familyRe ) ) next
	callCount++
	if ( guardDepth >= 0 ) next
	callName = substr( $0, RSTART, RLENGTH )
	sub( /[ (]$/, "", callName )
	sub( /^[^A-Za-z_]*/, "", callName )
	if ( scopeName != "file" ) {
		printf "violation\t%s:%d\t%s\t%s\n", FILENAME, FNR, scopeName, callName
		violationCount++
		next
	}
	## A call at file scope is judged once the whole file has been read: a file defining no function is a body its
	## caller sources, and one defining any has a file-scope call that nothing can have loaded for.
	openCount++
	openFile[openCount] = FILENAME
	openLine[openCount] = FNR
	openCall[openCount] = callName
}
END {
	if ( scanFailed ) exit 2
	for ( openIndex = 1 ; openIndex <= openCount ; openIndex++ ) {
		if ( fileFunctions[openFile[openIndex]] == 0 ) {
			printf "note\t%s:%d\tsourced-body\t%s\n", openFile[openIndex], openLine[openIndex], openCall[openIndex]
			noteCount++
			continue
		}
		printf "violation\t%s:%d\tfile\t%s\n", openFile[openIndex], openLine[openIndex], openCall[openIndex]
		violationCount++
	}
	printf "SCAN\tfiles=%d scopes=%d guards=%d calls=%d notes=%d violations=%d\n", fileCount, scopeCount, guardCount, callCount, noteCount, violationCount
}
