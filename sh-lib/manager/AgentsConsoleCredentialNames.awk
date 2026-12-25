## Takes with awk -F = a harness leg's script; gives, on one line, the credential names its `HARNESS_CREDENTIAL_NAMES` line declares, spaced: the words of the value that are capital letters, digits and `_`, starting with a capital.
$1 == "HARNESS_CREDENTIAL_NAMES" {
	sub( /^[^=]*=/, "", $0 )
	gsub( /[^A-Za-z0-9_]/, " ", $0 )
	credentialCount = split( $0, credentialParts, " " )
	credentialNames = ""
	for ( credentialIndex = 1 ; credentialIndex <= credentialCount ; credentialIndex ++ ) {
		if ( credentialParts[ credentialIndex ] !~ /^[A-Z][A-Z0-9_]*$/ ) { continue ; }
		if ( credentialNames != "" ) { credentialNames = credentialNames " " ; }
		credentialNames = credentialNames credentialParts[ credentialIndex ]
	}
	print credentialNames
	exit
}
