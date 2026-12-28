## AgentsRigPortalPersonAccess.awk -- three lines, the id, name and keywords (`a, b`) of a contact, then the rows of `--access-card` for them, as the frame `person-access` of the rig portal:
## {id, name, mayChange, asksOthers, tiers: [{scope, tier}], meta: [text], roles: [{keyword, title}], features: [{id, title, purpose, project, state, decided, by: []}], words: [{keyword, title, isRecorded, ways: [{layer, source, holders: [], isTaken}]}], offers: [{keyword, kind, isMany, title}]}.
## `decided` is the word that decides on a feature, held by the holders in `by`, or `default:<tier>` with the tier held. PERSON_MAY, PERSON_ASKS and PERSON_ALL in the environment are `true` or `false`. Without PERSON_ALL nothing tells of a hidden feature, of what was taken away, or of what may be given.
## For a role, as `role:<id>` in place of the contact, the one who has it alone and the role itself are left out.
## Use as `LC_ALL=C awk -f AgentsRigJsonEmit.awk -f AgentsRigPortalPersonAccess.awk`.
function addWord( wordText ) {
	if ( wordText == "" || ( wordText in wordPlaces ) || ( ! isAll && wordText ~ /^((show|hide):)?feature:/ ) ) { return ; }
	wordPlaces[wordText] = ++wordCount ; wordTexts[wordCount] = wordText
}
function emitField( fieldName, fieldText ) { printf "\"%s\":\"", fieldName ; emitText( fieldText ) ; printf "\"" ; }
function emitList( listName, listText,   listCount, listAt, listParts ) {
	if ( personId ~ /^role:/ ) { sub( /^user:[^ ]* /, "", listText ) ; }
	listCount = split( listText, listParts, " " ) ; printf "\"%s\":[", listName
	for ( listAt = 1 ; listAt <= listCount ; listAt++ ) { printf "%s\"", ( listAt == 1 ? "" : "," ) ; emitText( listParts[listAt] ) ; printf "\"" ; }
	printf "]"
}
BEGIN { FS = "\t" ; isAll = ( ENVIRON["PERSON_ALL"] == "true" ) ; }
NR == 1 { personId = $0 ; next ; }
NR == 2 { personName = $0 ; next ; }
NR == 3 {
	recordedCount = split( $0, recordedList, /, */ )
	for ( recordedAt = 1 ; recordedAt <= recordedCount ; recordedAt++ ) { recordedWords[recordedList[recordedAt]] = 1 ; addWord( recordedList[recordedAt] ) ; }
	next
}
personId ~ /^role:/ && ( $1 == "tier" || $1 == "way" && $2 == personId ) { next ; }
$1 == "tier" { tierScopes[++tierCount] = $2 ; tierValues[tierCount] = ( $3 == "-" ? "tier-moot" : $3 ) ; }
$1 == "meta" { metaTexts[++metaCount] = $2 ; }
$1 == "role" { wordTitles["role:" $2] = $3 ; if ( "role:" $2 != personId ) { roleWords[++roleCount] = "role:" $2 ; } }
$1 == "feature" && ( isAll || $3 != "hidden" ) { featureRows[++featureCount] = $0 ; }
$1 == "way" || ( $1 == "taken" && isAll ) { addWord( $2 ) ; wayRows[$2, ++wayCounts[$2]] = $0 ; }
$1 == "offer" { offerWords[++offerCount] = $2 ; offerKinds[offerCount] = $3 ; offerMany[offerCount] = ( $4 == "many" ? "true" : "false" ) ; wordTitles[$2] = $5 ; }
END {
	printf "{\"command\":\"person-access\",\"arguments\":{" ; emitField( "id", personId ) ; printf "," ; emitField( "name", personName )
	printf ",\"mayChange\":%s,\"asksOthers\":%s,\"tiers\":[", ENVIRON["PERSON_MAY"], ENVIRON["PERSON_ASKS"]
	for ( rowAt = 1 ; rowAt <= tierCount ; rowAt++ ) { printf "%s{", ( rowAt == 1 ? "" : "," ) ; emitField( "scope", tierScopes[rowAt] ) ; printf "," ; emitField( "tier", tierValues[rowAt] ) ; printf "}" ; }
	printf "],\"meta\":["
	for ( rowAt = 1 ; rowAt <= metaCount ; rowAt++ ) { printf "%s\"", ( rowAt == 1 ? "" : "," ) ; emitText( metaTexts[rowAt] ) ; printf "\"" ; }
	printf "],\"roles\":["
	for ( rowAt = 1 ; rowAt <= roleCount ; rowAt++ ) { printf "%s{", ( rowAt == 1 ? "" : "," ) ; emitField( "keyword", roleWords[rowAt] ) ; printf "," ; emitField( "title", wordTitles[roleWords[rowAt]] ) ; printf "}" ; }
	printf "],\"features\":["
	for ( rowAt = 1 ; rowAt <= featureCount ; rowAt++ ) {
		split( featureRows[rowAt], rowParts, "\t" ) ; printf "%s{", ( rowAt == 1 ? "" : "," )
		emitField( "id", rowParts[2] ) ; printf "," ; emitField( "title", rowParts[5] ) ; printf "," ; emitField( "purpose", rowParts[6] ) ; printf "," ; emitField( "project", rowParts[4] ) ; printf ","
		emitField( "state", rowParts[3] ) ; printf "," ; emitField( "decided", rowParts[7] ) ; printf "," ; emitList( "by", rowParts[8] ) ; printf "}"
	}
	printf "],\"words\":["
	for ( rowAt = 1 ; rowAt <= wordCount ; rowAt++ ) {
		plainText = wordTexts[rowAt] ; sub( /^(show|hide):/, "", plainText ) ; titleText = ( plainText in wordTitles ? wordTitles[plainText] : plainText )
		## a keyword that begins with an offered start has the title of the start, and then what follows it
		for ( offerAt = 1 ; offerAt <= offerCount && ! ( plainText in wordTitles ) ; offerAt++ ) {
			if ( offerWords[offerAt] ~ /:$/ && index( plainText, offerWords[offerAt] ) == 1 ) { titleText = wordTitles[offerWords[offerAt]] " " substr( plainText, length( offerWords[offerAt] ) + 1 ) ; break ; }
		}
		printf "%s{", ( rowAt == 1 ? "" : "," ) ; emitField( "keyword", wordTexts[rowAt] ) ; printf "," ; emitField( "title", titleText )
		printf ",\"isRecorded\":%s,\"ways\":[", ( wordTexts[rowAt] in recordedWords ? "true" : "false" )
		for ( wayAt = 1 ; wayAt <= wayCounts[wordTexts[rowAt]] ; wayAt++ ) {
			split( wayRows[wordTexts[rowAt], wayAt], rowParts, "\t" ) ; printf "%s{", ( wayAt == 1 ? "" : "," )
			emitField( "layer", rowParts[3] ) ; printf "," ; emitField( "source", rowParts[4] ) ; printf "," ; emitList( "holders", rowParts[5] ) ; printf ",\"isTaken\":%s}", ( rowParts[1] == "taken" ? "true" : "false" )
		}
		printf "]}"
	}
	printf "],\"offers\":["
	for ( offerAt = 1 ; isAll && offerAt <= offerCount ; offerAt++ ) {
		printf "%s{", ( offerAt == 1 ? "" : "," ) ; emitField( "keyword", offerWords[offerAt] ) ; printf "," ; emitField( "kind", offerKinds[offerAt] ) ; printf ",\"isMany\":%s,", offerMany[offerAt] ; emitField( "title", wordTitles[offerWords[offerAt]] ) ; printf "}"
	}
	print "]}}"
}
