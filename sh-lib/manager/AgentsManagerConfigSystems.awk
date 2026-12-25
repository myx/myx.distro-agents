## Takes TAB-separated rows -- `named <KEY> <scope>` for each key a system's catalogue names, and `<kind> <scope> <KEY>=<value>` for each key a scope holds -- and
## -v systemNames (the systems, spaces apart); gives for each system `none <system>` where no scope names one of its keys, else for each scope that does:
## `scope <system> <scope> <set|missing> <lacking keys, comma-joined>`, then a `key <KEY> <value>` row for each key the scope holds.
BEGIN { FS = "\t" ; systemCount = split( systemNames, systemList, " " ) ; }
{
	if ( $1 == "named" ) { keyName = $2 ; scopeName = $3 ; }
	else {
		scopeName = $2 ; keyName = substr( $0, length( $2 ) + 7 ) ;
		valueAt = index( keyName, "=" ) ;
		heldValue[scopeName, substr( keyName, 1, valueAt - 1 )] = substr( keyName, valueAt + 1 ) ;
		keyName = substr( keyName, 1, valueAt - 1 ) ;
	}
	for ( systemAt = 1 ; systemAt <= systemCount ; systemAt++ ) {
		if ( index( keyName, systemList[systemAt] "_" ) != 1 ) continue ;
		if ( !( ( systemAt, scopeName ) in scopeSeen ) ) { scopeSeen[systemAt, scopeName] = 1 ; scopeList[systemAt, ++scopeCount[systemAt]] = scopeName ; }
		if ( keyName !~ /^[A-Z][A-Z0-9_]*$/ || ( systemAt, scopeName, keyName ) in keySeen ) continue ;
		keySeen[systemAt, scopeName, keyName] = 1 ;
		keyList[systemAt, scopeName] = keyList[systemAt, scopeName] " " keyName ;
	}
}
END {
	for ( systemAt = 1 ; systemAt <= systemCount ; systemAt++ ) {
		groupName = tolower( systemList[systemAt] ) ;
		if ( !scopeCount[systemAt] ) print "none\t" groupName ;
		for ( scopeAt = 1 ; scopeAt <= scopeCount[systemAt] ; scopeAt++ ) {
			scopeName = scopeList[systemAt, scopeAt] ;
			keyCount = split( keyList[systemAt, scopeName], keyNames, " " ) ;
			scopeState = "missing" ; lackingKeys = "" ; heldRows = "" ;
			for ( keyAt = 1 ; keyAt <= keyCount ; keyAt++ ) {
				keyName = keyNames[keyAt] ;
				if ( heldValue[scopeName, keyName] == "" ) { lackingKeys = lackingKeys ( lackingKeys == "" ? "" : "," ) keyName ; continue ; }
				scopeState = "set" ;
				heldRows = heldRows "key\t" keyName "\t" heldValue[scopeName, keyName] "\n" ;
			}
			printf "scope\t%s\t%s\t%s\t%s\n%s", groupName, scopeName, scopeState, lackingKeys, heldRows ;
		}
	}
}
