#!/usr/bin/env awk

# Takes -F : and grant rows `<a>:<b>:<kind>:<grant>`. Gives the text after the third colon of each row whose kind is not tool, unresolved or deny and whose grant is no DenyEdit or DenyRead, once each.
$3 != "tool" && $3 != "unresolved" && $3 != "deny" && $4 !~ /^Deny(Edit|Read)\(/ {
	grantText = substr( $0, length( $1 ) + length( $2 ) + length( $3 ) + 4 ) ;
	if ( grantText != "" && ! seenGrant[grantText]++ ) { print grantText ; } ;
}
