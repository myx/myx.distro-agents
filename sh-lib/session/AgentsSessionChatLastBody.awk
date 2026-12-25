#!/usr/bin/env awk

# Prints the whole body of the last block a member spoke in a session chat file (AgentsTools.SessionChat.decl.include), the
# blank lines that end it left off. Takes the member in the environment MDAT_CHAT_MEMBER and the chat file as its input;
# prints nothing where the member has no block. Every closing brace is preceded by a `;` (reference/shell.md's awk axiom).

BEGIN { wantMember = ENVIRON["MDAT_CHAT_MEMBER"] ; }

/^20[0-9][0-9]-[0-9][0-9]-[0-9][0-9]T[0-9:]+Z [^ ]+ -> / {
	inBlock = ( $2 == wantMember ) ;
	if ( inBlock ) { lineCount = 0 ; }
	next ;
}

inBlock { bodyLine[++lineCount] = $0 ; }

END {
	while ( lineCount > 0 && bodyLine[lineCount] ~ /^[ \t\r]*$/ ) { lineCount-- ; }
	for ( lineAt = 1 ; lineAt <= lineCount ; lineAt++ ) { print bodyLine[lineAt] ; }
}
