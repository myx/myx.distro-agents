## AgentsRigPortalPartsFrame.awk -- the rows of AgentsRigPortalParts.awk as the frame `parts` of the rig portal: {parts: [{id, name, icon, start, calls, described}]}. `start` is the call that opens the part, empty where the person may make none and only sees a feature to ask for.
## A part whose project declares features has `features` with {id, state, title, purpose} for each that is open or shown. A hidden one is not named.
## A part that brings entries for the inbox, blocks for the dashboard or nodes for the directory has `inbox`, `dashboard` or `directory` with the call that gives them.
## `described` has {call, mode, purpose, fields} for each call its project describes, and a field is {name, kind, label, required, options}, with options for a choice or a several alone. An option is a text, or {id, name, hint, icon, refusal} from a row `option`, without what is empty.
## A field has as well what its rows `trait` say (hint, value, min, max, step, digits, unit, shows, isOpen), and `when`: {field, is} of the row `when`, the values as texts or booleans.
## `forms` has the text of a form template by its call, read here from the file of its row. The browser keeps places and words of it, and nothing else.
## The environment gives PARTS_SOURCE, the source tree. Use as `LC_ALL=C awk -f AgentsRigJsonEmit.awk -f AgentsRigPortalPartsFrame.awk`.
BEGIN { FS = "\t" ; split( "hint icon refusal", optionWords, " " ) ; printf "{\"command\":\"parts\",\"arguments\":{\"parts\":[" ; }
$1 == "part" { partIds[++partCount] = $2 ; partIcons[$2] = $6 ; partNames[$2] = $7 ; }
$1 == "call" { callLists[$2] = callLists[$2] ( callLists[$2] == "" ? "" : "," ) "\"" $3 "\"" ; callModes[$2, $3] = $4 ; if ( ! ( $2 in startCalls ) ) { startCalls[$2] = $3 ; } }
$1 ~ /^(inbox|dashboard|directory)$/ { shownCalls[$2] = shownCalls[$2] ",\"" $1 "\":\"" $3 "\"" ; }
$1 == "feature" && $4 != "hidden" { featureRows[$2, ++featureCounts[$2]] = $0 ; }
$1 == "about" { aboutRows[$2, ++aboutCounts[$2]] = $0 ; }
$1 == "field" { fieldRows[$2, $3, ++fieldCounts[$2, $3]] = $0 ; }
$1 == "option" { optionRows[$2, $3, $4, ++optionCounts[$2, $3, $4]] = $0 ; }
$1 == "trait" { traitRows[$2, $3, $4, ++traitCounts[$2, $3, $4]] = $0 ; }
$1 == "when" { whenRows[$2, $3, $4] = $0 ; }
$1 == "form" {
	formText = "" ; formState = 1
	while ( length( formText ) <= 8192 && ( formState = ( getline formLine < ( ENVIRON["PARTS_SOURCE"] "/" $4 ) ) ) > 0 ) { formText = formText formLine "\n" ; }
	if ( formState != 0 || formText == "" || length( formText ) > 8192 ) { print "portal parts: " $4 ": " $2 ": the form of " $3 " is no file of at most 8192 bytes: passed over" > "/dev/stderr" ; next ; }
	formCalls[$2, ++formCounts[$2]] = $3 ; formTexts[$2, $3] = formText
}
END {
	for ( partIndex = 1 ; partIndex <= partCount ; partIndex++ ) {
		partId = partIds[partIndex]
		printf "%s{\"id\":\"%s\",\"name\":\"", ( partIndex > 1 ? "," : "" ), partId ; emitText( partNames[partId] )
		printf "\",\"icon\":\"" ; emitText( partIcons[partId] ) ; printf "\",\"start\":\"%s\"%s,\"calls\":[%s],\"described\":[", startCalls[partId], shownCalls[partId], callLists[partId]
		for ( aboutIndex = 1 ; aboutIndex <= aboutCounts[partId] ; aboutIndex++ ) {
			split( aboutRows[partId, aboutIndex], aboutCells, "\t" )
			printf "%s{\"call\":\"%s\",\"mode\":\"%s\",\"purpose\":\"", ( aboutIndex > 1 ? "," : "" ), aboutCells[3], callModes[partId, aboutCells[3]] ; emitText( aboutCells[4] ) ; printf "\",\"fields\":["
			for ( fieldIndex = 1 ; fieldIndex <= fieldCounts[partId, aboutCells[3]] ; fieldIndex++ ) {
				split( fieldRows[partId, aboutCells[3], fieldIndex], fieldCells, "\t" )
				printf "%s{\"name\":\"%s\",\"kind\":\"%s\",\"label\":\"", ( fieldIndex > 1 ? "," : "" ), fieldCells[4], fieldCells[5] ; emitText( fieldCells[8] )
				printf "\",\"required\":%s", ( fieldCells[6] == "required" ? "true" : "false" )
				optionCount = split( fieldCells[7], optionList, "," )
				for ( optionIndex = 1 ; optionIndex <= optionCount ; optionIndex++ ) { printf "%s\"", ( optionIndex > 1 ? "," : ",\"options\":[" ) ; emitText( optionList[optionIndex] ) ; printf "\"" ; }
				fieldKey = partId SUBSEP aboutCells[3] SUBSEP fieldCells[4]
				for ( optionIndex = 1 ; optionIndex <= optionCounts[fieldKey] ; optionIndex++ ) {
					split( optionRows[fieldKey, optionIndex], rowCells, "\t" )
					printf "%s{\"id\":\"", ( optionIndex > 1 ? "," : ",\"options\":[" ) ; emitText( rowCells[5] ) ; printf "\",\"name\":\"" ; emitText( rowCells[6] ) ; printf "\""
					for ( wordIndex = 1 ; wordIndex <= 3 ; wordIndex++ ) { if ( rowCells[6 + wordIndex] != "" ) { printf ",\"%s\":\"", optionWords[wordIndex] ; emitText( rowCells[6 + wordIndex] ) ; printf "\"" ; } }
					printf "}"
				}
				printf "%s", ( optionCount || optionCounts[fieldKey] ? "]" : "" )
				for ( traitIndex = 1 ; traitIndex <= traitCounts[fieldKey] ; traitIndex++ ) {
					split( traitRows[fieldKey, traitIndex], traitCells, "\t" )
					printf ",\"%s\":", traitCells[5]
					if ( traitCells[6] == "json" ) { printf "%s", traitCells[7] ; } else { printf "\"" ; emitText( traitCells[7] ) ; printf "\"" ; }
				}
				if ( fieldKey in whenRows ) {
					split( whenRows[fieldKey], whenCells, "\t" )
					printf ",\"when\":{\"field\":\"%s\",\"is\":[", whenCells[5]
					valueCount = split( whenCells[7], valueList, "," )
					for ( valueIndex = 1 ; valueIndex <= valueCount ; valueIndex++ ) {
						printf "%s", ( valueIndex > 1 ? "," : "" )
						if ( whenCells[6] == "json" ) { printf "%s", valueList[valueIndex] ; } else { printf "\"" ; emitText( valueList[valueIndex] ) ; printf "\"" ; }
					}
					printf "]}"
				}
				printf "}"
			}
			printf "]}"
		}
		printf "]"
		for ( featureIndex = 1 ; featureIndex <= featureCounts[partId] ; featureIndex++ ) {
			split( featureRows[partId, featureIndex], featureCells, "\t" )
			printf "%s{\"id\":\"%s\",\"state\":\"%s\",\"title\":\"", ( featureIndex > 1 ? "," : ",\"features\":[" ), featureCells[3], featureCells[4] ; emitText( featureCells[5] )
			printf "\",\"purpose\":\"" ; emitText( featureCells[6] ) ; printf "\"}"
		}
		printf "%s", ( featureCounts[partId] ? "]" : "" )
		for ( formIndex = 1 ; formIndex <= formCounts[partId] ; formIndex++ ) { printf "%s\"%s\":\"", ( formIndex > 1 ? "," : ",\"forms\":{" ), formCalls[partId, formIndex] ; emitText( formTexts[partId, formCalls[partId, formIndex]] ) ; printf "\"" ; }
		printf "%s}", ( formCounts[partId] ? "}" : "" )
	}
	print "]}}"
}
