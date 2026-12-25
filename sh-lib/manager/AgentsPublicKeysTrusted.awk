#!/usr/bin/env awk

# Takes an authorized keys file. Gives `<n>|<type>|<key>|<comment>` for each of its key lines, n counting from 1. A key line has an ssh-, ecdsa- or sk- type followed by base64 text, and comment and blank lines are none.
/^[ \t]*(#|$)/ { next ; }
{
	for ( keyAt = 1 ; keyAt < NF ; keyAt++ ) { if ( $keyAt ~ /^(ssh-|ecdsa-|sk-)/ ) { break ; } ; } ;
	if ( keyAt >= NF || $keyAt !~ /^(ssh-|ecdsa-|sk-)/ || $(keyAt + 1) !~ /^[A-Za-z0-9+\/=]+$/ ) { next ; }
	commentText = "" ;
	for ( restAt = keyAt + 2 ; restAt <= NF ; restAt++ ) { commentText = commentText ( commentText == "" ? "" : " " ) $restAt ; } ;
	printf "%d|%s|%s|%s\n", ++keyTotal, $keyAt, $(keyAt + 1), commentText ;
}
