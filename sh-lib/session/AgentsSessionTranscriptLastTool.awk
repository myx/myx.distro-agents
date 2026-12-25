#!/usr/bin/env awk

# Takes a session transcript part. Gives `<stamp> <tool name>` of its last TOOL line, nothing where it has none.
$2 == "TOOL" { atStamp = $1 ; nameText = $3 ; }
END {
	if ( atStamp != "" ) { print atStamp " " nameText ; }
}
