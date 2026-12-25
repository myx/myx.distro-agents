#!/usr/bin/env awk

# One noting pass over a member's owed store (AgentsTools.OwedReplies.decl.include): stdin the renderings a Wait handed over, the
# store read by the file named in knownFile=, stdout the store the pass leaves. Loaded with -f beside AgentsOwedRepliesRule.awk,
# never run alone, with -v nowEpoch= skipText= ownerName= memberName= memberId= dismissedKeys= provedKeys=.
#
# A stored row leaves the store where its user is an account never owed or the member's own, where its address is dismissed,
# where it is the local mirror's second row of a message already held under that message's own ts, or where it does not
# address the member. A new row is kept under the same rule, in the same pass. Exit 3 where a stored row was dropped: stdout
# is then the whole store and the caller rewrites it. Exit 0 prints the new rows alone, and the caller appends them.

BEGIN {
	skipCount = split( skipText, skipList, " " ) ;
	for ( skipAt = 1 ; skipAt <= skipCount ; skipAt++ ) { if ( skipList[skipAt] != ownerName ) { notOwed[skipList[skipAt]] = 1 ; } ; }
	if ( knownFile != "" ) while ( ( getline storedLine < knownFile ) > 0 ) {
		split( storedLine, storedField, "\t" ) ;
		if ( storedField[2] == "" ) { continue ; }
		storedCount++ ;
		storedAt[storedCount] = storedField[1] ; storedKey[storedCount] = storedField[2] ;
		storedWho[storedCount] = storedField[3] ; storedBody[storedCount] = storedField[4] ; storedOwn[storedCount] = storedField[5] ;
		if ( owedStamp( storedField[2] ) ~ /\.000000$/ ) { storedMirror[storedCount] = 1 ; } else { realText[storedField[3] SUBSEP storedField[4]] = 1 ; }
		haveKey[storedField[2]] = 1 ; haveAt[owedStamp( storedField[2] )] = 1 ;
	}
	close( knownFile )
}

/^# replies to your post / { inOwnThread = 1 ; next ; }
/^# in / { inOwnThread = 0 ; next ; }
/^[0-9]+\.[0-9]+ \| [^|]+ \| / {
	if ( index( $0, "[tracking:" ) || index( $0, "[author-run:" ) || index( $0, "[addressee-run:" ) || index( $0, "[sender:" ) ) next ;
	if ( match( $0, /\[subtype: [^]]*\]/ ) && substr( $0, RSTART + 10, RLENGTH - 11 ) !~ /^(file_share|thread_broadcast|me_message)$/ ) next ;
	if ( index( $0, "[local: " ) ) next ;
	# A post this member sent is its own, however it arrived: the tooling's header names the sender before its arrow, and the
	# shared account of the team hides that from the author field.
	if ( index( $0, " → " ) > 0 ) {
		senderPart = substr( $0, 1, index( $0, " → " ) ) ;
		if ( index( senderPart, "*_" memberName "_*" ) > 0 || index( senderPart, memberName " @" ) > 0 ) next ;
		if ( memberId != "" && index( senderPart, "<@" memberId ">" ) > 0 ) next ;
	}
	if ( ( $3 in notOwed ) || $3 == memberName ) next ;
	if ( !match( $0, /\[reply-to: [a-z]+:[^]]+\]/ ) ) next ;
	rowKey = substr( $0, RSTART + 11, RLENGTH - 12 ) ;
	rowUser = $3 ;
	rowBody = $0 ; sub( /^[^|]*\| [^|]* \| /, "", rowBody ) ; gsub( /\[(tracking|author-run|addressee-run|sender|subtype|reactions|thread|file|voice|session|reply-to|inbox): [^]]*\] ?/, "", rowBody ) ; gsub( /\t/, " ", rowBody ) ; sub( / +$/, "", rowBody ) ;
	# The ask marker stays in the text: it is what proves the row names a message the tooling posted for an ask. A row the member
	# is addressed in which names nobody -- a reply under its own post, an inbox item it owns -- carries that as its own= field,
	# where the owed block can read it and the member cannot.
	ownFlag = ( inOwnThread || index( $0, "[inbox: " memberName "]" ) ) ? "own" : "" ;
	if ( rowBody ~ /^`+COMMIT:/ ) next ;
	if ( tolower( rowBody ) ~ /^(accept|return|reject)([^a-z]|$)/ ) next ;
	if ( ( rowKey in haveKey ) || ( owedStamp( rowKey ) in haveAt ) ) next ;
	haveKey[rowKey] = 1 ; haveAt[owedStamp( rowKey )] = 1 ;

	if ( owedStamp( rowKey ) !~ /\.000000$/ ) { realText[rowUser SUBSEP rowBody] = 1 ; }
	newCount++ ; newKey[newCount] = rowKey ; newWho[newCount] = rowUser ; newBody[newCount] = rowBody ; newOwn[newCount] = ownFlag ;
	if ( owedStamp( rowKey ) ~ /\.000000$/ ) { newMirror[newCount] = rowUser SUBSEP rowBody ; }
	if ( memberId == "" && rowBody ~ /<@U[A-Z0-9]+>/ ) { blindCount++ ; }
}

END {
	for ( storedNo = 1 ; storedNo <= storedCount ; storedNo++ ) {
		if ( ( storedWho[storedNo] in notOwed ) || storedWho[storedNo] == memberName ) { dropCount++ ; continue ; }
		if ( index( " " dismissedKeys " ", " " storedKey[storedNo] " " ) ) { dropCount++ ; continue ; }
		if ( ( storedNo in storedMirror ) && ( ( storedWho[storedNo] SUBSEP storedBody[storedNo] ) in realText ) ) { dropCount++ ; continue ; }
		if ( !owedAddressed( storedKey[storedNo], storedBody[storedNo], storedOwn[storedNo] ) ) { dropCount++ ; continue ; }
		keptStored = keptStored sprintf( "%s\t%s\t%s\t%s%s\n", storedAt[storedNo], storedKey[storedNo], storedWho[storedNo], storedBody[storedNo], ( storedOwn[storedNo] == "" ? "" : "\t" storedOwn[storedNo] ) ) ;
	}
	for ( newNo = 1 ; newNo <= newCount ; newNo++ ) {
		if ( index( " " dismissedKeys " ", " " newKey[newNo] " " ) || index( " " provedKeys " ", " " newKey[newNo] " " ) ) { continue ; }
		if ( ( newNo in newMirror ) && ( newMirror[newNo] in realText ) ) { continue ; }
		if ( !owedAddressed( newKey[newNo], newBody[newNo], newOwn[newNo] ) ) { continue ; }
		keptNew = keptNew sprintf( "%s\t%s\t%s\t%s%s\n", nowEpoch, newKey[newNo], newWho[newNo], newBody[newNo], ( newOwn[newNo] == "" ? "" : "\t" newOwn[newNo] ) ) ;
	}
	if ( blindCount ) { printf "WARNING: %d message(s) of the arrivals name an account id, and no member id is cached for %s, so none of them is owed to it\n", blindCount, memberName > "/dev/stderr" ; }
	if ( dropCount ) { printf "%s%s", keptStored, keptNew ; exit 3 ; }
	printf "%s", keptNew
}
