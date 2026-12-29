## Takes the manual; HELP_SYNTAX_WANT names a `--` word, or the start of one where it ends in `-`.
## Gives each syntax line of the manual's head that names it.
BEGIN { helpWant = ENVIRON["HELP_SYNTAX_WANT"] ; }
/^##/ { exit ; }
index( $0, "📘 syntax: " ) == 1 {
	wordCount = split( substr( $0, length( "📘 syntax: " ) + 1 ), lineWords, " " ) ; wantNamed = 0
	for ( wordAt = 2 ; wordAt <= wordCount ; wordAt++ ) {
		altText = lineWords[wordAt] ; gsub( /[][()<>]/, "", altText ) ; sub( /\.\.\.$/, "", altText ) ;
		altCount = split( altText, altWords, "|" ) ;
		for ( altAt = 1 ; altAt <= altCount ; altAt++ ) { if ( altWords[altAt] ~ /^--/ && ( altWords[altAt] == helpWant || ( helpWant ~ /-$/ && index( altWords[altAt], helpWant ) == 1 ) ) ) wantNamed = 1 ; } ;
	}
	if ( wantNamed ) print
}
