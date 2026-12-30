## AgentsRigPortalParts.awk -- the parts of the rig portal one person may open. Takes on stdin the row `tiers <every tier, the lowest first, with a space between>`, the rows of `--access-read` for the person and the role, then a row `declared <project> <part id> <folder>` a declaration, then the `part.list` files as arguments.
## Gives `part <id> <project> <folder> <tier held> <icon> <name>` and, in the order of its list, `call <id> <call> <read|write>` for each call the person may make. A part with neither such a call nor a feature that is shown is left out.
## Each feature of a part adds `feature <id> <feature> <open|shown|hidden> <title> <purpose>`, and each field or column that needs a feature the person has not open adds `cut <id> <call> <name>`. Each declared call the person may not make adds `closed <id> <call>`. The rows `keyword` and `meta` of the person pass through.
## A described call adds `about <id> <call> <purpose>`, then `field <id> <call> <name> <kind> <required|optional> <options> <label>` for each of its fields. Its fields may come from a syntax line of the help instead (AgentsRigSyntaxFields.awk).
## After its `field` row come, where declared: `option <id> <call> <field> <option id> <name> <hint> <icon> <refusal>` each, `trait <id> <call> <field> <frame key> <text|json> <value>` each, and `when <id> <call> <field> <other field> <text|json> <values, by commas>`. A field that shows by a cut field is cut too.
## The first `inbox`, the first `dashboard` and the first `directory` row that names such a reading call adds `<that word> <id> <call>`. The first `form` row of a call adds `form <id> <call> <file below the source tree>`.
## The first `subject` row of a writing call adds `subject <id> <call> <field>`, the field whose value the log takes for whom or for what the call writes.
## The tier held is that of the row `held` of the project. The environment gives PARTS_SOURCE, the source tree. Use as `LC_ALL=C awk -f AgentsRigSyntaxFields.awk -f AgentsRigPortalParts.awk - <list file>...`.
BEGIN { FS = "\t" ; }
## a tier opens to whoever holds it for the project, any other word to whoever has the feature of that name open
function opensAt( opensWord ) {
	return ( tierRank[opensWord] ? tierRank[heldTier] >= tierRank[opensWord] : featureStates[opensWord] == "open" ) ;
}
function showPart() { if ( partId in partRows ) { printf "%s", partRows[partId] ; delete partRows[partId] ; } }
NR == FNR && $1 == "tiers" { for ( tierNumber = split( $2, tierWords, " " ) ; tierNumber > 0 ; tierNumber-- ) { tierRank[tierWords[tierNumber]] = tierNumber ; } }
NR == FNR && $1 == "held" { heldTiers[$2] = $3 ; }
NR == FNR && $1 == "feature" { featureStates[$2] = $3 ; featureProjects[$2] = $4 ; featureTexts[$2] = $5 "\t" $6 ; }
NR == FNR && ( $1 == "keyword" || $1 == "meta" ) { print ; }
NR == FNR && $1 == "declared" {
	listPath = ENVIRON["PARTS_SOURCE"] "/" $2 "/" $4 "/part.list"
	if ( ( $3 in partProjects ) || ( listPath in partOfFile ) ) { print "portal parts: " $2 ": " $3 " or its folder is declared already: passed over" > "/dev/stderr" ; next ; }
	partProjects[$3] = $2 ; partFolders[$3] = $4 ; partOfFile[listPath] = $3
}
NR == FNR { next ; }
## a folder declared twice is named twice, and its second reading finds no part
FNR == 1 { partId = partOfFile[FILENAME] ; delete partOfFile[FILENAME] ; heldTier = heldTiers[partProjects[partId]] ; }
partId == "" { next ; }
$1 == "part" && ! ( partId in partOpen ) && ( $4 == "" || opensAt( $4 ) ) { partOpen[partId] ; partRows[partId] = sprintf( "part\t%s\t%s\t%s\t%s\t%s\t%s\n", partId, partProjects[partId], partFolders[partId], heldTier, $3, $2 ) ; }
! ( partId in partOpen ) { next ; }
$1 == "feature" && featureProjects[$2] == partProjects[partId] {
	if ( featureStates[$2] == "shown" ) { showPart() ; }
	printf "feature\t%s\t%s\t%s\t%s\n", partId, $2, featureStates[$2], featureTexts[$2] ; delete featureProjects[$2]
}
$1 == "call" && $2 ~ /^[a-z0-9-]+$/ && ( $3 == "read" || $3 == "write" ) && opensAt( $4 ) { showPart() ; openCalls[partId, $2] = $3 ; printf "call\t%s\t%s\t%s\n", partId, $2, $3 ; }
$1 == "call" && ! ( ( partId, $2 ) in openCalls ) { closedCalls[partId "\t" $2] = partId SUBSEP $2 ; }
$1 == "needs" && ( ( partId, $2 ) in openCalls ) && ! opensAt( $4 ) { cutFields[partId, $2, $3] ; printf "cut\t%s\t%s\t%s\n", partId, $2, $3 ; }
$1 == "about" && ( ( partId, $2 ) in openCalls ) && ! ( ( partId, $2 ) in aboutCalls ) && $3 != "" { aboutCalls[partId, $2] = $3 ; aboutOrder[++aboutCount] = partId SUBSEP $2 ; }
$1 == "syntax" && ( ( partId, $2 ) in aboutCalls ) {
	fieldCount = ( $3 ~ /^[A-Za-z0-9][A-Za-z0-9._\/-]*$/ && $3 !~ /\.\./ ? syntaxFields( ENVIRON["PARTS_SOURCE"] "/" partProjects[partId] "/" $3, $4, $5 ) : -1 )
	if ( fieldCount < 0 ) { print "portal parts: " partProjects[partId] ": " partId ": the syntax of " $2 " cannot be read: the call is not described" > "/dev/stderr" ; delete aboutCalls[partId, $2] ; next ; }
	for ( fieldIndex = 1 ; fieldIndex <= fieldCount ; fieldIndex++ ) {
		fieldNames[partId, $2, syntaxNames[fieldIndex]] = syntaxKinds[fieldIndex] ; optionCells[partId, $2, syntaxNames[fieldIndex]] = syntaxOptions[fieldIndex]
		fieldRows[partId, $2, ++fieldCounts[partId, $2]] = syntaxNames[fieldIndex] "\t" syntaxKinds[fieldIndex] "\t" syntaxNeeds[fieldIndex] "\t" syntaxOptions[fieldIndex] "\t" syntaxLabels[fieldIndex]
	}
}
$1 == "field" && ( ( partId, $2 ) in aboutCalls ) {
	if ( $3 !~ /^[A-Za-z][A-Za-z0-9-]*$/ || ( ( partId, $2, $3 ) in fieldNames ) || $4 !~ /^(text|long|number|flag|choice|several|moment|day|clock|mail|phone|map)$/ || $5 !~ /^(required|optional)$/ || ( $6 != "" && $4 != "choice" && $4 != "several" ) || $7 == "" ) {
		print "portal parts: " partProjects[partId] ": " partId ": the field " $3 " of " $2 " is not declared right: passed over" > "/dev/stderr" ; next
	}
	fieldNames[partId, $2, $3] = $4 ; optionCells[partId, $2, $3] = $6 ; fieldRows[partId, $2, ++fieldCounts[partId, $2]] = $3 "\t" $4 "\t" $5 "\t" $6 "\t" $7
}
## a field has its options in the cell of its row or in rows of their own, never both
$1 == "option" && ( ( partId, $2 ) in aboutCalls ) {
	fieldKey = partId SUBSEP $2 SUBSEP $3
	if ( ! ( fieldKey in fieldNames ) || fieldNames[fieldKey] !~ /^(choice|several)$/ || optionCells[fieldKey] != "" || $4 !~ /^[A-Za-z0-9][A-Za-z0-9._-]*$/ || $5 == "" || ( ( fieldKey, $4 ) in optionsSeen ) ) {
		print "portal parts: " partProjects[partId] ": " partId ": the option " $4 " of " $3 " of " $2 " is not declared right: passed over" > "/dev/stderr" ; next
	}
	optionsSeen[fieldKey, $4] ; optionIds[fieldKey] = optionIds[fieldKey] ( optionIds[fieldKey] == "" ? "" : "," ) $4
	fieldExtras[fieldKey] = fieldExtras[fieldKey] sprintf( "option\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\n", partId, $2, $3, $4, $5, $6, $7, $8 )
}
## the form says how the value goes into the frame: as a text, or as it stands where it is a number or a boolean in JSON
$1 == "trait" && ( ( partId, $2 ) in aboutCalls ) {
	fieldKey = partId SUBSEP $2 SUBSEP $3 ; fieldKind = ( fieldKey in fieldNames ? fieldNames[fieldKey] : "" )
	isNumber = ( $5 ~ /^-?(0|[1-9][0-9]*)(\.[0-9]+)?$/ ) ; traitForm = ""
	if ( ( $4 == "hint" && fieldKind != "" ) || ( $4 == "value" && fieldKind ~ /^(text|long|choice|day|clock|mail|phone)$/ ) || ( $4 == "unit" && fieldKind == "number" ) || ( $4 == "shows" && fieldKind == "choice" && $5 ~ /^(menu|tabs|radio)$/ ) ) { traitForm = "text" ; }
	if ( ( fieldKind == "number" && ( ( $4 ~ /^(value|min|max)$/ && isNumber ) || ( $4 == "step" && isNumber && $5 + 0 > 0 ) || ( $4 == "digits" && $5 ~ /^[0-9]$/ ) ) ) || ( fieldKind == "flag" && ( ( $4 == "value" && $5 ~ /^(true|false)$/ ) || ( $4 == "open" && $5 == "true" ) ) ) || ( fieldKind ~ /^(text|long|mail|phone)$/ && $4 == "max" && $5 ~ /^(0|[1-9][0-9]*)$/ ) ) { traitForm = "json" ; }
	if ( traitForm == "" || $5 == "" || ( ( fieldKey, $4 ) in traitsSeen ) ) {
		print "portal parts: " partProjects[partId] ": " partId ": the trait " $4 " of " $3 " of " $2 " is not declared right: passed over" > "/dev/stderr" ; next
	}
	traitsSeen[fieldKey, $4]
	## the start of a choice waits for its options
	if ( $4 == "value" && fieldKind == "choice" ) { startValues[fieldKey] = $5 ; next ; }
	fieldExtras[fieldKey] = fieldExtras[fieldKey] sprintf( "trait\t%s\t%s\t%s\t%s\t%s\t%s\n", partId, $2, $3, ( $4 == "open" ? "isOpen" : $4 ), traitForm, $5 )
}
## a condition that is not right takes its field with it, since a field that shows when it must not is worse than none
$1 == "when" && ( ( partId, $2 ) in aboutCalls ) {
	fieldKey = partId SUBSEP $2 SUBSEP $3
	if ( fieldKey in whenOthers ) {
		whenBroken[fieldKey] ; print "portal parts: " partProjects[partId] ": " partId ": a second condition of " $3 " of " $2 ": the field is passed over" > "/dev/stderr" ; next
	}
	whenOthers[fieldKey] = $4 ; whenValues[fieldKey] = $5
	if ( ! ( fieldKey in fieldNames ) || ! ( ( partId, $2, $4 ) in fieldNames ) ) {
		whenBroken[fieldKey] ; print "portal parts: " partProjects[partId] ": " partId ": the condition of " $3 " of " $2 " is not declared right: the field is passed over" > "/dev/stderr"
	}
}
$1 ~ /^(inbox|dashboard|directory)$/ && ( ( partId, $2 ) in openCalls ) && ! ( ( partId, $1 ) in shownCalls ) {
	if ( openCalls[partId, $2] != "read" ) { print "portal parts: " partProjects[partId] ": " partId ": the call " $2 " writes, so the " $1 " cannot use it: passed over" > "/dev/stderr" ; next ; }
	shownCalls[partId, $1] ; printf "%s\t%s\t%s\n", $1, partId, $2
}
$1 == "form" && ( ( partId, $2 ) in openCalls ) && ! ( ( partId, $2 ) in formCalls ) {
	if ( $3 !~ /^[A-Za-z0-9][A-Za-z0-9._\/-]*$/ || $3 ~ /\.\./ ) { print "portal parts: " partProjects[partId] ": " partId ": the form of " $2 " names no file of its project: passed over" > "/dev/stderr" ; next ; }
	formCalls[partId, $2] ; printf "form\t%s\t%s\t%s/%s\n", partId, $2, partProjects[partId], $3
}
$1 == "subject" && ( ( partId, $2 ) in openCalls ) && ! ( ( partId, $2 ) in subjectCalls ) {
	if ( openCalls[partId, $2] != "write" ) { print "portal parts: " partProjects[partId] ": " partId ": the call " $2 " reads, so it logs no subject: passed over" > "/dev/stderr" ; next ; }
	if ( $3 !~ /^[A-Za-z][A-Za-z0-9-]*$/ ) { print "portal parts: " partProjects[partId] ": " partId ": the subject of " $2 " names no field: passed over" > "/dev/stderr" ; next ; }
	subjectCalls[partId, $2] ; printf "subject\t%s\t%s\t%s\n", partId, $2, $3
}
END {
	## a call declared twice may be open by its other row
	for ( closedCall in closedCalls ) { if ( ! ( closedCalls[closedCall] in openCalls ) ) { printf "closed\t%s\n", closedCall ; } }
	for ( aboutIndex = 1 ; aboutIndex <= aboutCount ; aboutIndex++ ) {
		if ( ! ( aboutOrder[aboutIndex] in aboutCalls ) ) { continue ; }
		split( aboutOrder[aboutIndex], aboutPair, SUBSEP )
		printf "about\t%s\t%s\t%s\n", aboutPair[1], aboutPair[2], aboutCalls[aboutOrder[aboutIndex]]
		## in the order of declaration, so the other field of a condition is settled first: kept, cut or left out
		for ( fieldIndex = 1 ; fieldIndex <= fieldCounts[aboutOrder[aboutIndex]] ; fieldIndex++ ) {
			fieldRow = fieldRows[aboutOrder[aboutIndex], fieldIndex]
			fieldName = substr( fieldRow, 1, index( fieldRow, "\t" ) - 1 ) ; fieldKey = aboutOrder[aboutIndex] SUBSEP fieldName
			if ( fieldKey in cutFields ) { continue ; }
			if ( fieldKey in whenOthers ) {
				otherKey = aboutOrder[aboutIndex] SUBSEP whenOthers[fieldKey]
				if ( otherKey in cutFields ) { cutFields[fieldKey] ; printf "cut\t%s\t%s\t%s\n", aboutPair[1], aboutPair[2], fieldName ; continue ; }
			}
			if ( fieldNames[fieldKey] ~ /^(choice|several)$/ && optionCells[fieldKey] optionIds[fieldKey] == "" ) {
				print "portal parts: " partProjects[aboutPair[1]] ": " aboutPair[1] ": the field " fieldName " of " aboutPair[2] " has no option: passed over" > "/dev/stderr" ; continue
			}
			if ( fieldKey in whenOthers ) {
				if ( fieldKey in whenBroken ) { continue ; }
				otherKind = ( otherKey in keptFields ? fieldNames[otherKey] : "" )
				valueSet = "," ( otherKind == "flag" ? "true,false" : otherKind == "choice" ? optionCells[otherKey] optionIds[otherKey] : "" ) ","
				valueCount = split( whenValues[fieldKey], valueList, "," )
				while ( valueCount && valueList[valueCount] != "" && index( valueSet, "," valueList[valueCount] "," ) ) { valueCount-- ; }
				if ( whenValues[fieldKey] == "" || valueCount ) {
					print "portal parts: " partProjects[aboutPair[1]] ": " aboutPair[1] ": the condition of " fieldName " of " aboutPair[2] " is not declared right: the field is passed over" > "/dev/stderr" ; continue
				}
			}
			keptFields[fieldKey]
			printf "field\t%s\t%s\t%s\n%s", aboutPair[1], aboutPair[2], fieldRow, fieldExtras[fieldKey]
			if ( fieldKey in startValues ) {
				if ( startValues[fieldKey] !~ /,/ && index( "," optionCells[fieldKey] optionIds[fieldKey] ",", "," startValues[fieldKey] "," ) ) { printf "trait\t%s\t%s\t%s\tvalue\ttext\t%s\n", aboutPair[1], aboutPair[2], fieldName, startValues[fieldKey] ; }
				else { print "portal parts: " partProjects[aboutPair[1]] ": " aboutPair[1] ": the trait value of " fieldName " of " aboutPair[2] " is not declared right: passed over" > "/dev/stderr" ; }
			}
			if ( fieldKey in whenOthers ) { printf "when\t%s\t%s\t%s\t%s\t%s\t%s\n", aboutPair[1], aboutPair[2], fieldName, whenOthers[fieldKey], ( otherKind == "flag" ? "json" : "text" ), whenValues[fieldKey] ; }
		}
	}
}
