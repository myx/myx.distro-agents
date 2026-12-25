#!/usr/bin/env awk

# Takes -v keyNumber and an authorized keys file. Gives the file without its keyNumber-th key line, every other line as it stands. A key line is one with an ssh-, ecdsa- or sk- type followed by base64 text.
/^[ \t]*(#|$)/ { print ; next ; }
{
	for ( fieldIndex = 1 ; fieldIndex < NF ; fieldIndex++ ) { if ( $fieldIndex ~ /^(ssh-|ecdsa-|sk-)/ ) { break ; } ; } ;
	if ( fieldIndex < NF && $fieldIndex ~ /^(ssh-|ecdsa-|sk-)/ && $(fieldIndex + 1) ~ /^[A-Za-z0-9+\/=]+$/ ) {
		totalCount++ ;
		if ( totalCount == keyNumber ) { next ; }
	}
	print ;
}
