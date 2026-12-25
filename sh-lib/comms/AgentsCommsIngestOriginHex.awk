#!/usr/bin/env awk

# Takes -v baseName. Gives three hex characters of its name, the same for the same name.
BEGIN {
	for ( charAt = 1 ; charAt <= length( baseName ) ; charAt++ ) { hashSum = ( hashSum * 31 + index( "abcdefghijklmnopqrstuvwxyz0123456789", substr( baseName, charAt, 1 ) ) ) % 4096 ; } ;
	printf "%03X", hashSum ;
}
