#!/usr/bin/env awk

# Takes a contact record, with -v want. rc 0 where its slack-id or slack-conversation holds that account.

$0 == "---" { fenceCount++ ; if ( fenceCount > 1 ) { exit ; } ; next ; }
fenceCount == 1 && /^(slack-id|slack-conversation): / {
	coordinateText = $0 ;
	sub( /^[a-z-]+: /, "", coordinateText ) ;
	valueTotal = split( coordinateText, oneValue, "," ) ;
	for ( valueAt = 1 ; valueAt <= valueTotal ; valueAt++ ) {
		accountValue = oneValue[valueAt] ;
		gsub( /^[[:space:]]+|[[:space:]]+$/, "", accountValue ) ;
		sub( /^[^:]+:/, "", accountValue ) ;
		if ( accountValue == wantAccount ) { accountFound = 1 ; exit ; }
	}
}
END { exit accountFound ? 0 : 1 ; }
