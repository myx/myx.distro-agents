## Takes a scope's `NAME=value` lines, with -v commandName and the scope's name in the environment digestScope; gives `NAME TAB value` for each setting, the last value of a name winning, in the order first met;
## a line whose name is no setting (capital letters, digits and `_`) is counted and named in one line on stderr, and not listed.
{
	valueAt = index( $0, "=" ) ;
	keyName = substr( $0, 1, valueAt - 1 ) ;
	if ( keyName == "" ) next ;
	if ( !( keyName in keyValue ) ) keyList[++keyCount] = keyName ;
	keyValue[keyName] = substr( $0, valueAt + 1 ) ;
}
END {
	for ( keyAt = 1 ; keyAt <= keyCount ; keyAt++ ) {
		if ( keyList[keyAt] !~ /^[A-Z][A-Z0-9_]*$/ ) { oddCount++ ; continue ; }
		print keyList[keyAt] "\t" keyValue[keyList[keyAt]] ;
	}
	if ( oddCount ) printf "# %s --manager-config-digest: the scope \047%s\047 holds %d line(s) whose name is not a setting\047s -- capital letters, digits and _ -- so they are not listed\n", commandName, ENVIRON["digestScope"], oddCount > "/dev/stderr" ;
}
