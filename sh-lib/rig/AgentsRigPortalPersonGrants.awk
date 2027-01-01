## AgentsRigPortalPersonGrants.awk -- two lines, the id and name of a contact, then a row `<tool> TAB <target> TAB <giver> TAB <time> TAB <end>` for each standing permission, as the frame `person-grants` of the rig portal:
## {id, name, grants: [{tool, target, by, at, ends}]}. The times are ISO 8601 in UTC, and `ends` is empty for one without an end.
## Use as `LC_ALL=C awk -f AgentsRigJsonEmit.awk -f AgentsRigPortalPersonGrants.awk`.
function emitField( fieldName, fieldText ) { printf "\"%s\":\"", fieldName ; emitText( fieldText ) ; printf "\"" ; }
function isoTime( stampText ) {
	if ( stampText !~ /^[0-9]+T[0-9]+Z$/ || length( stampText ) != 16 ) { return "" ; }
	return substr( stampText, 1, 4 ) "-" substr( stampText, 5, 2 ) "-" substr( stampText, 7, 2 ) "T" substr( stampText, 10, 2 ) ":" substr( stampText, 12, 2 ) ":" substr( stampText, 14, 2 ) "Z"
}
BEGIN { FS = "\t" ; printf "{\"command\":\"person-grants\",\"arguments\":{" ; }
NR == 1 { emitField( "id", $0 ) ; next ; }
NR == 2 { printf "," ; emitField( "name", $0 ) ; printf ",\"grants\":[" ; next ; }
NF > 3 {
	printf "%s{", ( grantCount++ ? "," : "" ) ; emitField( "tool", $1 ) ; printf "," ; emitField( "target", $2 ) ; printf "," ; emitField( "by", $3 )
	printf "," ; emitField( "at", isoTime( $4 ) ) ; printf "," ; emitField( "ends", isoTime( $5 ) ) ; printf "}"
}
END { print "]}}" ; }
