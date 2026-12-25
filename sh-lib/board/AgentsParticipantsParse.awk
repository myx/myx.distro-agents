#!/usr/bin/env awk
# THE ONE PARSE of a `participants:` value, for every reader of it: the shell predicate beside this file and
# the awk programs that preload it. An entry is a member, then optionally one parenthetical of its own notes.
# Commas or whitespace outside a parenthetical separate the members; a comma or space inside it never does.

## The members a value names on one line, space-separated, one a name.
function participantsMembers( participantsValue,    restText, entryPiece, parenDepth, pieceLength, charAt, charText, memberName, openAt, wordList, wordCount, wordAt, memberNames ) {
	memberNames = ""
	restText = participantsValue "\n"
	while ( restText != "" ) {
		entryPiece = restText
		parenDepth = 0
		pieceLength = length( entryPiece )
		for ( charAt = 1 ; charAt <= pieceLength ; charAt++ ) {
			charText = substr( entryPiece, charAt, 1 )
			if ( charText == "(" ) { parenDepth++ ; continue ; }
			if ( charText == ")" ) { if ( parenDepth > 0 ) parenDepth-- ; continue ; }
			if ( charText == "," && parenDepth == 0 ) break
		}
		restText = ( charAt <= pieceLength ) ? substr( entryPiece, charAt + 1 ) : ""
		entryPiece = ( charAt <= pieceLength ) ? substr( entryPiece, 1, charAt - 1 ) : entryPiece
		openAt = index( entryPiece, "(" )
		memberName = ( openAt > 0 ) ? substr( entryPiece, 1, openAt - 1 ) : entryPiece
		wordCount = split( memberName, wordList, /[ \t\r\n]+/ )
		for ( wordAt = 1 ; wordAt <= wordCount ; wordAt++ ) {
			if ( wordList[wordAt] == "" ) continue
			memberNames = memberNames ( memberNames == "" ? "" : " " ) wordList[wordAt]
		}
	}
	return memberNames
}

## Whether a value names memberName: 1 yes, 0 no.
function participantsHas( participantsValue, memberName,    memberNames, memberList, memberCount, memberAt ) {
	if ( memberName == "" ) return 0
	memberNames = participantsMembers( participantsValue )
	memberCount = split( memberNames, memberList, " " )
	for ( memberAt = 1 ; memberAt <= memberCount ; memberAt++ ) {
		if ( memberList[memberAt] == memberName ) return 1
	}
	return 0
}

BEGIN {
	if ( parseMode == "" ) { }
	else if ( parseMode == "members" ) { print participantsMembers( ENVIRON["PARTICIPANTS_VALUE"] ) ; exit 0 ; }
	else if ( parseMode == "has" ) { print participantsHas( ENVIRON["PARTICIPANTS_VALUE"], ENVIRON["PARTICIPANTS_MEMBER"] ) ; exit 0 ; }
	else { exit 2 ; }
}
