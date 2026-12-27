## AgentsRigPortalAccessHolders.awk -- the rows of `--access-holders`, those of one contact together, as the frame `access-holders` of the rig portal: {keyword, people: [{id, name, ways: [{keyword, layer, source, holders: []}]}]}.
## HOLDERS_KEYWORD in the environment is the keyword that was asked for. Use as `LC_ALL=C awk -f AgentsRigJsonEmit.awk -f AgentsRigPortalAccessHolders.awk`.
function emitField( fieldName, fieldText ) { printf "\"%s\":\"", fieldName ; emitText( fieldText ) ; printf "\"" ; }
BEGIN {
	FS = "\t"
	printf "{\"command\":\"access-holders\",\"arguments\":{" ; emitField( "keyword", ENVIRON["HOLDERS_KEYWORD"] ) ; printf ",\"people\":["
}
$1 != "holder" { next ; }
$2 == personId { printf "," ; }
$2 != personId {
	printf "%s{", ( personId == "" ? "" : "]}," ) ; personId = $2
	emitField( "id", $2 ) ; printf "," ; emitField( "name", $3 ) ; printf ",\"ways\":["
}
{
	printf "{" ; emitField( "keyword", $4 ) ; printf "," ; emitField( "layer", $5 ) ; printf "," ; emitField( "source", $6 ) ; printf ",\"holders\":["
	holderCount = split( $7, holderWords, " " )
	for ( holderAt = 1 ; holderAt <= holderCount ; holderAt++ ) { printf "%s\"", ( holderAt == 1 ? "" : "," ) ; emitText( holderWords[holderAt] ) ; printf "\"" ; }
	printf "]}"
}
END { print ( personId == "" ? "" : "]}" ) "]}}" ; }
