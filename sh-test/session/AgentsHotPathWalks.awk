#!/usr/bin/env awk

# Takes a source file of the tooling, with fileName set by -v to its name relative to the package. Prints one line `<fileName>|<function>` for each walk it holds of a store of run records, board items,
# session stores, inboxes, pending questions or vaults, the function being empty for a walk at file level. A comment, a `type` load guard, a glob that names one file and a `case` pattern are no walk.

## A walk is matched by function; a top-level walk keeps an empty function.
/^[A-Za-z_][A-Za-z0-9_]*\(\)[ \t]*\{/ { functionName = $0 ; sub( /\(\).*/, "", functionName ) ; split( "", pendingVar ) ; split( "", vaultReadVar ) ; split( "", vaultRootVar ) ; next ; }
/^\}/ { functionName = "" ; split( "", pendingVar ) ; split( "", vaultReadVar ) ; split( "", vaultRootVar ) ; next ; }
/^[ \t]*(#|type )/ { next ; }

{

	lineText = $0
	## A walk written through the leaf variable of a store is a walk of that store: `"$agentsSpawnedStoreLeaf"/*/` reads every folder as the literal does.
	if ( lineText ~ /\$agents(Spawned|Session)StoreLeaf"?\/\*\// ) { print fileName "|" functionName ; next ; }

	## pending-store walks: a glob, recursive grep or find over the store or its closed/ folder, named literally or by a variable holding it.
	pendingLine = lineText
	while ( match( pendingLine, /[A-Za-z_][A-Za-z0-9_]*="[^"]*\/\.local\/agents\/pending"/ ) ) {
		pendingName = substr( pendingLine, RSTART, RLENGTH ) ; sub( /=.*/, "", pendingName ) ; pendingVar[pendingName] = 1
		pendingLine = substr( pendingLine, RSTART + RLENGTH )
	}
	if ( lineText ~ /(agents|")\/pending(\/closed)?(\/"|"\/|\/)\*[^ ]*\)/ ) { next ; }
	if ( lineText ~ /(agents|")\/pending(\/closed)?(\/"|"\/|\/)\*/ ) { print fileName "|" functionName ; next ; }
	if ( lineText ~ /(grep -[A-Za-z]*r[A-Za-z]* |find )[^|;]*agents\/pending"/ ) { print fileName "|" functionName ; next ; }
	pendingHit = 0
	for ( pendingName in pendingVar ) {
		pendingRef = "\"\\$\\{?" pendingName "\\}?\""
		if ( lineText ~ ( pendingRef "/(closed\"?/)?\\*" ) || lineText ~ ( "(grep -[A-Za-z]*r[A-Za-z]* |find )[^|;]*" pendingRef ) ) { pendingHit = 1 ; break ; }
	}
	if ( pendingHit ) { print fileName "|" functionName ; next ; }

	## vault walks through the place roots: a store path built from the loop variable of a roots walk, then
	## tested as a file. The vault the data root names is no walk of other vaults.
	vaultLine = lineText
	while ( match( vaultLine, /read -r[ \t]+[A-Za-z_][A-Za-z0-9_]*/ ) ) {
		vaultRead = substr( vaultLine, RSTART, RLENGTH ) ; sub( /.*[ \t]/, "", vaultRead ) ; vaultReadVar[vaultRead] = 1
		vaultLine = substr( vaultLine, RSTART + RLENGTH )
	}
	if ( lineText ~ /^[ \t]*[A-Za-z_][A-Za-z0-9_]*=/ ) {
		vaultName = lineText ; sub( /^[ \t]*/, "", vaultName ) ; sub( /=.*/, "", vaultName )
		for ( vaultRead in vaultReadVar ) { if ( lineText ~ ("[$][{]?" vaultRead "[%]") ) { vaultRootVar[vaultName] = 1 ; break ; } ; }
	}
	if ( lineText ~ /\[[^]]*-(f|d)[ \t]/ ) {
		for ( vaultName in vaultRootVar ) { if ( lineText ~ ("[$][{]?" vaultName "[}]?/vault/") ) { print fileName "|" functionName ; next ; } ; }
	}

	## spawned store walks; a case pattern is none.
	if ( lineText ~ /(^|[ \t;])case [^|;]* in [^ ]*spawned\/\*\/\*\.spawn\.md\)/ ) { next ; }
	if ( lineText ~ /spawned"?\/\*\/\*\.spawn\.md|spawned"?\/\*\/"?\*\.spawn|[Ss]pawned"\*\/\*\.spawn\.md|find "?\$[{A-Za-z_}:%\/-]*\/?\.local\/agents\/spawned|find "\$[A-Za-z]+Agents"\/spawned/ ) { print fileName "|" functionName ; next ; }
	if ( lineText ~ /spawned"?\/\*\/"? *(;|do)/ ) { print fileName "|" functionName ; next ; }
	## A stat, ls or test that takes a glob over every folder of a store: one syscall per folder, on each call.
	if ( lineText ~ /(^|[^A-Za-z0-9_.-])(stat|ls|test|\[)[ \t][^|;]*(spawned|agents\/sessions|inboxes|board)"?\/\*\/"?([ )\x27]|$)/ ) { print fileName "|" functionName ; next ; }
	## A helper whose whole job is such a walk is a walk at each of its callers, where the cost lands.
	if ( lineText ~ /AgentsSpawnedStoreNewestInto([^A-Za-z]|$)/ ) { print fileName "|" functionName ; next ; }
	## board store walks.
	if ( lineText ~ /board"?\/(\*|[a-z-]+|"?\$[a-zA-Z{}:-]+"?)\/[a-z.-]*\*[a-z.-]*\.md|board"?\/\*\/"?\*[" ;]|find "?\$\{?MDAT_DATA_ROOT[^ ]*board/ ) { print fileName "|" functionName ; next ; }
	## session-store and inbox walks; a case pattern or a one-file glob is none.
	if ( lineText ~ /agents\/sessions"?\/\*\/[^ ]*\)/ ) { next ; }
	if ( lineText ~ /sessions"?\/\*\/[a-z.]*\/?"?\$/ ) { next ; }
	if ( lineText ~ /inboxes"?\/\*\/([a-z.]+\/)?"\$\{?[A-Za-z_][A-Za-z0-9_]*\}?(\.[a-z]+)?"([^\/*]|$)/ ) { next ; }
	if ( lineText ~ /inboxes"?\/\*\/[^ ]*\)|inboxes"?\/[A-Za-z0-9_.-]+(\/[A-Za-z0-9_.-]+)?"?\/\*[^ ]*\)/ ) { next ; }
	if ( lineText ~ /agents\/sessions"?\/\*\/|inboxes"?\/\*\/|inboxes"?\/[A-Za-z0-9_.-]+(\/[A-Za-z0-9_.-]+)?"?\/\*|find "?\$\{?MMDAPP[^ ]*\/(sessions|inboxes)|find "?\$\{?MDAT_DATA_ROOT[^ ]*inboxes\/|grep -[A-Za-z]*r[A-Za-z]* [^|;]*inboxes/ ) { print fileName "|" functionName ; next ; }
	## registry rebuilds over the spawned store, read whole by design.
	if ( lineText ~ /AgentsToolsRegistrySpawnedSessionsRebuild|AgentsToolsRegistrySpawnedSessions([^A-Za-z]|$)|AgentsToolsRegistryRenderSpawnedSessions([^A-Za-z]|$)/ ) { print fileName "|" functionName ; }
}
