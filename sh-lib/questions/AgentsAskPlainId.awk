#!/usr/bin/env awk
## Takes the text of one field on standard input.
## Prints the first word that is an internal id or a bare uuid, and nothing where there is none.
## An internal id is its prefix and a date or a hex run: `task-20261114T0902Z-...`,
## `refusal-f76d9a57`, `session-<uuid>`. A bare uuid is one too, as a permission
## request showed. A prefix alone is ordinary English, so `session-level` and
## `task-force` are no id and are left alone.
{
	wordTotal = split( $0, wordList, " " ) ;
	for ( wordNo = 1 ; wordNo <= wordTotal ; wordNo++ ) {
		wordText = wordList[wordNo] ;
		gsub( /[][(),.:;]/ , "", wordText ) ;
		if ( wordText ~ /^[0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f]-[0-9a-f][0-9a-f][0-9a-f][0-9a-f]-[0-9a-f][0-9a-f][0-9a-f][0-9a-f]-[0-9a-f][0-9a-f][0-9a-f][0-9a-f]-[0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f]$/ ) { print wordText ; exit ; }
		if ( wordText ~ /^[0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f]$/ && wordText ~ /[a-f]/ ) { print wordText ; exit ; }
		if ( wordText !~ /^(ask|refusal|task|dispatch|epic|inquiry|interview|note|reflection|warning|transcript|session|board)-/ ) { continue ; }
		if ( wordText ~ /-[0-9][0-9][0-9][0-9][0-9][0-9][0-9][0-9][TZ]/ || wordText ~ /-[0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f]($|-)/ ) { print wordText ; exit ; }
	} ;
} ;
