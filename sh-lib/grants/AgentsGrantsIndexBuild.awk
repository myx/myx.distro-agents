#!/usr/bin/env awk

## AgentsGrantsIndexBuild.awk -- the grants index (AgentsTools.Grants.decl.include), from one tagged
## stream on stdin, TAB-separated, run with AgentsGrantsPattern.awk loaded first:
##   head    <the index header line>
##   real    <literal directory> <the same, resolved>
##   member  <name>                                  every member a `*` row reaches
##   place   <name> <kind> <ceiling> <path>          the merged place list
##   floor   <read|write> <glob>                     every member's floor
##   grant   <member:workspace:kind:grant>           every workspace's permissions registry;
##                                                   a grant `approve:Edit(/glob)` is a write
##                                                   by approval: its files are read as a read
##                                                   grant reads them, and an Edit or a Write
##                                                   of one is held for the human-owner's
##                                                   approval (AgentsTools.InternOpChange.exec.include),
##                                                   ahead of every floor and standing row
## Prints the index, one row per line, TAB-separated:
##   *        ceiling <path>/** <pattern> <read-only|read-write> <place>   deepest first
##   <member> <read|write|approve|tool|deny-read|deny-write|deny-tool|unset-read|unset-write|unresolved> <glob or tool text> <pattern or -> <floor|standing> <note>
##   end
## A member's unset rows come first, so a walk that meets an allow or a deny has seen every unset.
## Fully unrolled: a `*` row is one row per member, and a write by approval is two rows, read
## and approve. A write row on a read-only place is a read row, with one warning, and so is a
## write by approval there; an unresolved row is kept, never matched, with one warning --
## here for another workspace's row (-v selfName=<this workspace's name>), its own install having
## said it for its own.

BEGIN { FS = "\t" ; OFS = "\t" ; headLine = "" ; memberCount = 0 ; placeCount = 0 ; floorCount = 0 ; grantCount = 0 ; }

## -v indexMode=bases: only the literal directory each path starts with, once each, for its
## caller to resolve and hand back as `real` lines.
indexMode == "bases" {
	baseDir = ""
	if ( $1 == "place" && $5 ~ /^\// ) baseDir = $5
	else if ( $1 == "floor" && $3 ~ /^\// ) baseDir = grantsGlobBase( $3 )
	else if ( $1 == "grant" && match( $0, /:(Deny|Unset)?(Edit|Read)\(\/.*\)$/ ) ) {
		baseDir = substr( $0, RSTART + 1, RLENGTH - 2 ) ; sub( /^[A-Za-z]*\(/, "", baseDir ) ; sub( /^\/\/+/, "/", baseDir ) ; baseDir = grantsGlobBase( baseDir )
	}
	if ( baseDir != "" && baseDir != "/" && !( baseDir in baseSeen ) ) { baseSeen[baseDir] = 1 ; print baseDir ; }
	next
}

$1 == "head" { headLine = substr( $0, 6 ) ; next ; }
$1 == "real" { realOf[$2] = $3 ; next ; }
$1 == "member" { if ( $2 != "" && $2 != "*" && !( $2 in isMember ) ) { isMember[$2] = 1 ; memberOrder[++memberCount] = $2 ; } next ; }
$1 == "place" {
	if ( $5 !~ /^\// ) next
	placeCount++ ; placeName[placeCount] = $2 ; placeCeiling[placeCount] = $4 ; placePath[placeCount] = resolvedPath( $5 )
	next
}
$1 == "floor" { if ( $3 ~ /^\// ) { floorCount++ ; floorVerb[floorCount] = $2 ; floorGlob[floorCount] = resolvedGlob( $3 ) ; } next ; }
$1 == "grant" {
	rowLine = substr( $0, 7 )
	colonAt = index( rowLine, ":" ) ; if ( !colonAt ) next
	whoName = substr( rowLine, 1, colonAt - 1 ) ; rowLine = substr( rowLine, colonAt + 1 )
	colonAt = index( rowLine, ":" ) ; if ( !colonAt ) next
	wsName = substr( rowLine, 1, colonAt - 1 ) ; rowLine = substr( rowLine, colonAt + 1 )
	colonAt = index( rowLine, ":" ) ; if ( !colonAt ) next
	kindWord = substr( rowLine, 1, colonAt - 1 ) ; grantText = substr( rowLine, colonAt + 1 )
	if ( whoName == "" || grantText == "" ) next
	if ( kindWord == "tool" ) { verbWord = "tool" ; globValue = grantText ; }
	else if ( kindWord == "deny" && grantText ~ /^deny-tool:./ ) { verbWord = "deny-tool" ; globValue = substr( grantText, 11 ) ; }
	else if ( kindWord == "unresolved" ) { verbWord = "unresolved" ; globValue = grantText ; }
	else if ( grantText ~ /^Edit\(\/.*\)$/ ) { verbWord = "write" ; globValue = substr( grantText, 6, length( grantText ) - 6 ) ; }
	else if ( grantText ~ /^approve:Edit\(\/.*\)$/ ) { verbWord = "approve" ; globValue = substr( grantText, 14, length( grantText ) - 14 ) ; }
	else if ( grantText ~ /^Read\(\/.*\)$/ ) { verbWord = "read" ; globValue = substr( grantText, 6, length( grantText ) - 6 ) ; }
	else if ( grantText ~ /^DenyEdit\(\/.*\)$/ ) { verbWord = "deny-write" ; globValue = substr( grantText, 10, length( grantText ) - 10 ) ; }
	else if ( grantText ~ /^DenyRead\(\/.*\)$/ ) { verbWord = "deny-read" ; globValue = substr( grantText, 10, length( grantText ) - 10 ) ; }
	else if ( grantText ~ /^UnsetEdit\(\/.*\)$/ ) { verbWord = "unset-write" ; globValue = substr( grantText, 11, length( grantText ) - 11 ) ; }
	else if ( grantText ~ /^UnsetRead\(\/.*\)$/ ) { verbWord = "unset-read" ; globValue = substr( grantText, 11, length( grantText ) - 11 ) ; }
	else next
	if ( verbWord != "tool" && verbWord != "deny-tool" && verbWord != "unresolved" ) { sub( /^\/\/+/, "/", globValue ) ; globValue = resolvedGlob( globValue ) ; }
	noteText = wsName ":" kindWord
	if ( ( verbWord == "write" || verbWord == "approve" ) && ( placeNo = placeOf( grantsGlobBase( globValue ) ) ) && placeCeiling[placeNo] == "read-only" ) {
		verbWord = "read"
		if ( !( ( whoName SUBSEP globValue ) in cappedSaid ) ) {
			cappedSaid[whoName SUBSEP globValue] = 1
			printf( "⚠️ WARNING: grants: the write grant of %s on %s (declared in %s) is capped to read: %s is a read-only place\n", whoName, globValue, wsName, placeName[placeNo] ) > "/dev/stderr"
		}
	}
	## Said where it was declared (--make-agents-indices there); here only for another workspace.
	if ( verbWord == "unresolved" && wsName != selfName && !( ( whoName SUBSEP globValue ) in unresolvedSaid ) ) {
		unresolvedSaid[whoName SUBSEP globValue] = 1
		printf( "⚠️ WARNING: grants: an unresolved grant of %s is kept as a row that admits nothing: %s (declared in %s)\n", whoName, globValue, wsName ) > "/dev/stderr"
	}
	grantCount++ ; grantWho[grantCount] = whoName ; grantVerb[grantCount] = verbWord ; grantGlob[grantCount] = globValue ; grantNote[grantCount] = noteText
	if ( whoName != "*" && !( whoName in isMember ) ) { isMember[whoName] = 1 ; memberOrder[++memberCount] = whoName ; }
	next
}

## A path with its longest resolved literal directory put in place of its spelling.
function resolvedPath( pathText,    partText ) {
	if ( pathText in realOf ) return realOf[pathText]
	partText = pathText
	while ( partText != "" && partText != "/" ) {
		sub( /\/[^\/]*$/, "", partText )
		if ( partText in realOf ) return realOf[partText] substr( pathText, length( partText ) + 1 )
	}
	return pathText
}
function resolvedGlob( givenGlob,    baseDir ) {
	baseDir = grantsGlobBase( givenGlob )
	if ( baseDir == "/" ) return givenGlob
	return resolvedPath( baseDir ) substr( givenGlob, length( baseDir ) + 1 )
}

## The deepest place holding a path, or 0.
function placeOf( searchPath,    placeAt, bestPlace, bestLength ) {
	bestPlace = 0 ; bestLength = -1
	for ( placeAt = 1 ; placeAt <= placeCount ; placeAt++ ) {
		if ( searchPath != placePath[placeAt] && index( searchPath, placePath[placeAt] "/" ) != 1 && placePath[placeAt] != "/" ) continue
		if ( length( placePath[placeAt] ) > bestLength ) { bestPlace = placeAt ; bestLength = length( placePath[placeAt] ) ; }
	}
	return bestPlace
}

function emitRow( whoName, verbWord, globValue, fromWord, noteText,    keyText ) {
	keyText = whoName SUBSEP verbWord SUBSEP globValue
	if ( keyText in emittedKey ) return
	emittedKey[keyText] = 1
	print whoName, verbWord, globValue, ( verbWord != "tool" && verbWord != "deny-tool" && verbWord != "unresolved" ) ? grantsGlobPattern( globValue ) : "-", fromWord, noteText
}

END {
	if ( indexMode == "bases" ) exit
	print headLine
	## Every place, deepest first: the first one holding a path decides its ceiling.
	for ( orderAt = 1 ; orderAt <= placeCount ; orderAt++ ) orderList[orderAt] = orderAt
	for ( orderAt = 2 ; orderAt <= placeCount ; orderAt++ ) {
		for ( swapAt = orderAt ; swapAt > 1 && length( placePath[orderList[swapAt]] ) > length( placePath[orderList[swapAt - 1]] ) ; swapAt-- ) { swapTemp = orderList[swapAt] ; orderList[swapAt] = orderList[swapAt - 1] ; orderList[swapAt - 1] = swapTemp ; }
	}
	for ( orderAt = 1 ; orderAt <= placeCount ; orderAt++ ) {
		placeNo = orderList[orderAt]
		if ( ( placePath[placeNo] ) in ceilingDone ) continue
		ceilingDone[placePath[placeNo]] = 1
		print "*", "ceiling", placePath[placeNo] "/**", grantsGlobPattern( placePath[placeNo] "/**" ), placeCeiling[placeNo], placeName[placeNo]
	}
	for ( memberAt = 1 ; memberAt <= memberCount ; memberAt++ ) {
		whoName = memberOrder[memberAt]
		for ( grantAt = 1 ; grantAt <= grantCount ; grantAt++ ) {
			if ( grantVerb[grantAt] ~ /^unset-/ && ( grantWho[grantAt] == whoName || grantWho[grantAt] == "*" ) ) emitRow( whoName, grantVerb[grantAt], grantGlob[grantAt], "standing", grantNote[grantAt] )
		}
		for ( grantAt = 1 ; grantAt <= grantCount ; grantAt++ ) {
			if ( grantWho[grantAt] != whoName && grantWho[grantAt] != "*" ) continue
			## A write by approval reads what it may change: its read row, then its approve row.
			if ( grantVerb[grantAt] == "approve" ) emitRow( whoName, "read", grantGlob[grantAt], "standing", grantNote[grantAt] )
			emitRow( whoName, grantVerb[grantAt], grantGlob[grantAt], "standing", grantNote[grantAt] )
		}
		for ( floorAt = 1 ; floorAt <= floorCount ; floorAt++ ) emitRow( whoName, floorVerb[floorAt], floorGlob[floorAt], "floor", "floor" )
	}
	print "end"
}
