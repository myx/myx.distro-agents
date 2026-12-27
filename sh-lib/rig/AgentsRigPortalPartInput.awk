## AgentsRigPortalPartInput.awk -- the JSON object that the program of a part gets on stdin: {"person": {account, name, tier, keywords, meta, features}, "role", "arguments": {part, call, values}}. `features` has the state of each feature of the part, a hidden one too.
## Takes the rows `keyword`, `meta` and `feature` of AgentsRigPortalParts.awk, then the last row `values <JSON>`, which goes in as it is and may run over further lines.
## The environment gives PART_ACCOUNT, PART_NAME, PART_TIER, PART_ROLE, PART_ID and PART_CALL. Use as `LC_ALL=C awk -f AgentsRigJsonEmit.awk -f AgentsRigPortalPartInput.awk`.
BEGIN { FS = "\t" ; }
function emitAfter( afterText, stringText ) { printf "%s\"", afterText ; emitText( stringText ) ; printf "\"" ; }
valuesSeen { printf "\n%s", $0 ; next ; }
$1 == "keyword" { keywordTexts[++keywordCount] = $2 ; }
$1 == "meta" { metaTexts[++metaCount] = $2 ; }
$1 == "feature" && $2 == ENVIRON["PART_ID"] { featureNames[++featureCount] = $3 ; featureStates[featureCount] = $4 ; }
$1 == "values" {
	emitAfter( "{\"person\":{\"account\":", ENVIRON["PART_ACCOUNT"] ) ; emitAfter( ",\"name\":", ENVIRON["PART_NAME"] ) ; emitAfter( ",\"tier\":", ENVIRON["PART_TIER"] )
	printf ",\"keywords\":["
	for ( textAt = 1 ; textAt <= keywordCount ; textAt++ ) { emitAfter( ( textAt > 1 ? "," : "" ), keywordTexts[textAt] ) ; }
	printf "],\"meta\":["
	for ( textAt = 1 ; textAt <= metaCount ; textAt++ ) { emitAfter( ( textAt > 1 ? "," : "" ), metaTexts[textAt] ) ; }
	printf "],\"features\":{"
	for ( textAt = 1 ; textAt <= featureCount ; textAt++ ) { printf "%s\"%s\":\"%s\"", ( textAt > 1 ? "," : "" ), featureNames[textAt], featureStates[textAt] ; }
	emitAfter( "}},\"role\":", ENVIRON["PART_ROLE"] ) ; emitAfter( ",\"arguments\":{\"part\":", ENVIRON["PART_ID"] ) ; emitAfter( ",\"call\":", ENVIRON["PART_CALL"] )
	printf ",\"values\":%s", substr( $0, 8 ) ; valuesSeen = 1
}
END { print "}}" ; }
