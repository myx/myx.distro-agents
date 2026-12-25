#!/usr/bin/env awk
# THE ONE PARSE of a routine's `executors:` value. Read by AgentsTools.RoutineExecutors.include for every
# shell caller, and preloaded by the awk programs that read many routine files in one pass, so one rule
# answers everywhere.
# An entry is a member, then optionally one parenthetical of its own comma-separated parameters. Entries are
# separated by a comma, which is the separator the spawner has always read, so `the coordinator and friends` is
# one entry naming no member exactly as it read before this rule. Within an entry, the parenthetical is the
# override, and the member is the text before it, its edges trimmed. A parenthetical is sealed: a comma inside it
# separates parameters, never entries, wherever a space stands before it.

## A word with its edges trimmed.
function trimmedD( rawText ) {
	gsub( /^[ \t]+|[ \t]+$/, "", rawText )
	return rawText
}

## The entries of a value, as `<member>\034<parameters>` from 1, both trimmed. An entry naming nothing is kept
## as an empty row: a comma with nothing between, or a trailing one, is a fault the caller reports, never a
## silent drop. Returns the count.
function routineExecutorsEntries( executorsValue, entryRows,   restText, entryPiece, parenDepth, charAt, pieceLength, charText, memberName, paramText, openAt, entryCount ) {
	entryCount = 0
	restText = executorsValue "\n"
	if ( executorsValue == "" ) return 0
	while ( restText != "" ) {
		entryPiece = restText
		## The entry ends at the first comma outside a parenthetical.
		parenDepth = 0 ; openAt = 0 ; pieceLength = length( entryPiece )
		for ( charAt = 1 ; charAt <= pieceLength ; charAt++ ) {
			charText = substr( entryPiece, charAt, 1 )
			if ( charText == "(" ) { parenDepth++ ; if ( openAt == 0 ) openAt = charAt ; continue ; }
			if ( charText == ")" ) { if ( parenDepth > 0 ) parenDepth-- ; continue ; }
			if ( charText == "," && parenDepth == 0 ) break
		}
		restText = ( charAt <= pieceLength ) ? substr( entryPiece, charAt + 1 ) : ""
		entryPiece = ( charAt <= pieceLength ) ? substr( entryPiece, 1, charAt - 1 ) : entryPiece
		memberName = entryPiece ; paramText = ""
		openAt = index( entryPiece, "(" )
		if ( openAt > 0 ) {
			memberName = substr( entryPiece, 1, openAt - 1 )
			paramText = substr( entryPiece, openAt + 1 )
			sub( /)[ \t]*$/, "", paramText )
			gsub( /[()]/, "", paramText )
		}
		entryCount++ ; entryRows[entryCount] = trimmedD( memberName ) "\034" trimmedD( paramText )
	}
	return entryCount
}

## The parameters the entry for a member carries, as written, and "" where it carries none: the entry naming
## that member, else a `<type>-*` of its type, else the `magic-team` or `*` that is every member.
function routineExecutorsParams( executorsValue, memberName,   entryRows, entryCount, entryAt, splitParts, entryName, entryParams, wantType ) {
	entryCount = routineExecutorsEntries( executorsValue, entryRows )
	wantType = ""
	if ( index( memberName, "-" ) > 0 ) wantType = substr( memberName, 1, index( memberName, "-" ) ) "*"
	for ( entryAt = 1 ; entryAt <= entryCount ; entryAt++ ) {
		split( entryRows[entryAt], splitParts, "\034" )
		entryName = splitParts[1] ; entryParams = splitParts[2]
		if ( entryParams == "" ) continue
		if ( entryName == memberName ) return entryParams
		if ( wantType != "" && entryName == wantType ) return entryParams
		if ( entryName == "magic-team" || entryName == "*" ) return entryParams
	}
	return ""
}

## The members a value names on one line, space-separated, one an entry: the form a reader that tests one entry
## takes. An entry's own parenthetical is set aside first, so no parameter ever reaches that test.
function routineExecutorsMemberList( executorsValue,   entryRows, entryCount, entryAt, splitParts, memberNames ) {
	entryCount = routineExecutorsEntries( executorsValue, entryRows )
	memberNames = ""
	for ( entryAt = 1 ; entryAt <= entryCount ; entryAt++ ) {
		split( entryRows[entryAt], splitParts, "\034" )
		if ( splitParts[1] == "" ) continue
		memberNames = memberNames ( memberNames == "" ? "" : " " ) splitParts[1]
	}
	return memberNames
}

## The members a value names on one line, space-separated, one a name wherever a comma or a whitespace run stands
## outside a parenthetical: the form a reader that tests one name against a set takes, and the reading the
## validator and the partition reader have always made of a value that separates its members by a space.
function routineExecutorsMembers( executorsValue,   entryRows, entryCount, entryAt, splitParts, memberNames, wordList, wordCount, wordAt ) {
	entryCount = routineExecutorsEntries( executorsValue, entryRows )
	memberNames = ""
	for ( entryAt = 1 ; entryAt <= entryCount ; entryAt++ ) {
		split( entryRows[entryAt], splitParts, "\034" )
		wordCount = split( splitParts[1], wordList, /[ \t]+/ )
		for ( wordAt = 1 ; wordAt <= wordCount ; wordAt++ ) {
			if ( wordList[wordAt] == "" ) continue
			memberNames = memberNames ( memberNames == "" ? "" : " " ) wordList[wordAt]
		}
	}
	return memberNames
}

## The answer for a shell caller: the mode is `parseMode`, passed with -v, the value EXECUTORS_VALUE and the member
## EXECUTORS_MEMBER. A caller that preloads this file for its functions passes no mode, and nothing is printed.
BEGIN {
	## NO MODE IS A PRELOAD: the caller's own program runs and this file only defines the functions. It used to `exit 0` here, which ended the
	## caller's awk as well - the fast reader of the routines printed no row at all, and every screen that read that list said "none".
	if ( parseMode == "" ) { }
	else if ( parseMode == "entries" ) {
		entryCount = routineExecutorsEntries( ENVIRON["EXECUTORS_VALUE"], entryRows )
		for ( entryAt = 1 ; entryAt <= entryCount ; entryAt++ ) { split( entryRows[entryAt], splitParts, "\034" ) ; printf "%s\t%s\n", splitParts[1], splitParts[2] ; }
		exit 0
	}
	else if ( parseMode == "params" ) { print routineExecutorsParams( ENVIRON["EXECUTORS_VALUE"], ENVIRON["EXECUTORS_MEMBER"] ) ; exit 0 ; }
	else if ( parseMode == "members" ) { print routineExecutorsMembers( ENVIRON["EXECUTORS_VALUE"] ) ; exit 0 ; }
	else { print routineExecutorsMemberList( ENVIRON["EXECUTORS_VALUE"] ) ; exit 0 ; }
}
