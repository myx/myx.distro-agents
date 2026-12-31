## AgentsRigPortalMemberRead.awk -- the rows of `--manager-team-member-read` and then those of `--manager-team-member-files` as the frame `member-record` of the rig portal: {name, state, facts, grants, files}.
## A fact is {name, text}: first what the member is for, with no name, then what it says of itself. A grant is {kind, access, covers, from, ends}, a file {name, bytes, isText}. A setting, and the folder a member is set up in, are left out.
## Use as `LC_ALL=C awk -f AgentsRigJsonEmit.awk -f AgentsRigPortalMemberRead.awk`.
function fieldText( rowField ) { if ( rowField == "-" ) { return "" ; } gsub( /_/, " ", rowField ) ; return rowField ; }
BEGIN { FS = "\t" ; }
$1 == "member" && ! memberSeen++ { printf "{\"command\":\"member-record\",\"arguments\":{\"name\":\"%s\",\"state\":\"%s\",", $2, ( $10 == "-" ? "" : $10 ) ; }
$1 == "info" && $2 == "description" && $3 != "-" { factNames[++factCount] = "" ; factTexts[factCount] = fieldText( $3 ) ; }
$1 == "bullet" { factNames[++factCount] = fieldText( $2 ) ; factTexts[factCount] = fieldText( $3 ) ; }
$1 == "grant" { grantRows[++grantCount] = $0 ; }
$1 == "file" { fileRows[++fileCount] = $0 ; }
END {
	printf "\"facts\":["
	for ( factAt = 1 ; factAt <= factCount ; factAt++ ) {
		printf "%s{\"name\":\"", ( factAt > 1 ? "," : "" ) ; emitText( factNames[factAt] ) ; printf "\",\"text\":\"" ; emitText( factTexts[factAt] ) ; printf "\"}"
	}
	printf "],\"grants\":["
	for ( grantAt = 1 ; grantAt <= grantCount ; grantAt++ ) {
		split( grantRows[grantAt], rowFields, "\t" )
		printf "%s{\"kind\":\"", ( grantAt > 1 ? "," : "" ) ; emitText( fieldText( rowFields[2] ) )
		printf "\",\"access\":\"" ; emitText( fieldText( rowFields[3] ) )
		printf "\",\"covers\":\"" ; emitText( rowFields[5] == "-" ? rowFields[4] : rowFields[5] )
		printf "\",\"from\":\"" ; emitText( fieldText( rowFields[6] ) )
		printf "\",\"ends\":\"" ; emitText( fieldText( rowFields[7] ) ) ; printf "\"}"
	}
	printf "],\"files\":["
	for ( fileAt = 1 ; fileAt <= fileCount ; fileAt++ ) {
		split( fileRows[fileAt], rowFields, "\t" )
		printf "%s{\"name\":\"", ( fileAt > 1 ? "," : "" ) ; emitText( rowFields[2] ) ; printf "\",\"bytes\":%d,\"isText\":%s}", rowFields[3], ( rowFields[4] == "yes" ? "true" : "false" )
	}
	print "]}}"
}
