## Takes the wait include; gives each kind its `agentsWaitSourceKinds=` line names, a line each.
/^agentsWaitSourceKinds="/ {
	kindsLine = $0
	sub(/^[^"]*"/, "", kindsLine)
	sub(/".*/, "", kindsLine)
	kindCount = split(kindsLine, kindWord, " ")
	for ( kindAt = 1 ; kindAt <= kindCount ; kindAt++ ) { print kindWord[kindAt] ; }
}
