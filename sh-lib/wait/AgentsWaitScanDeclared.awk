#!/usr/bin/env awk
## Takes the input-scan definition lines of a routine. Prints `<count>:<first>`, the count of its scans that are not `none` and the name of the last one.
NF > 0 && $1 != "none" {
	declCount++ ;
	firstText = $1 ;
}
END {
	print declCount + 0 ":" firstText ;
}
