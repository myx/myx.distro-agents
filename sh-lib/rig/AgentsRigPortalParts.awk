## AgentsRigPortalParts.awk -- the parts of the rig portal one person may open. Takes on stdin the rows of `--all-contacts` and `--product-map`, then a row `declared <project> <part id> <folder>` a declaration, then the `portal-part.list` files as arguments.
## Gives `part <id> <project> <folder> <tier held> <icon> <name>` and, in the order of its list, `call <id> <call> <read|write>` for each call the person may make.
## A described call adds `about <id> <call> <purpose>`, then `field <id> <call> <name> <kind> <required|optional> <options> <label>` for each of its fields. Its fields may come from a syntax line of the help instead (AgentsRigSyntaxFields.awk).
## The first `inbox`, the first `dashboard` and the first `directory` row that names such a reading call adds `<that word> <id> <call>`. The first `form` row of a call adds `form <id> <call> <file below the source tree>`.
## The tier held is the highest over the products of the project, where an entry of the person for a product counts before the team tier. A project of no product takes the team tier. In the role `product:<id>` that product alone counts.
## The environment gives PARTS_CONTACT, PARTS_TIER, PARTS_ROLE (empty for every role) and PARTS_SOURCE, the source tree. Use as `LC_ALL=C awk -f AgentsRigSyntaxFields.awk -f AgentsRigPortalParts.awk - <list file>...`.
BEGIN {
	FS = "\t"
	split( "tier-moot tier-contact tier-client tier-admin tier-owner", tierWords, " " )
	for ( tierNumber in tierWords ) { tierRank[tierWords[tierNumber]] = tierNumber + 0 ; }
	teamTier = "tier-moot" ; partsRole = ENVIRON["PARTS_ROLE"]
}
NR == FNR && $1 == "contact" && $2 == ENVIRON["PARTS_CONTACT"] {
	teamTier = $9
	scopeCount = split( $7, scopeEntries, "," )
	for ( scopeIndex = 1 ; scopeIndex <= scopeCount ; scopeIndex++ ) { if ( split( scopeEntries[scopeIndex], scopePair, "=" ) == 2 ) { ownTier[scopePair[1]] = scopePair[2] ; } }
}
NR == FNR && $1 == "projprod" { projectProducts[$2] = projectProducts[$2] " " $3 ; }
NR == FNR && $1 == "declared" {
	listPath = ENVIRON["PARTS_SOURCE"] "/" $2 "/" $4 "/portal-part.list"
	if ( ( $3 in partProjects ) || ( listPath in partOfFile ) ) { print "portal parts: " $2 ": " $3 " or its folder is declared already: passed over" > "/dev/stderr" ; next ; }
	partProjects[$3] = $2 ; partFolders[$3] = $4 ; partOfFile[listPath] = $3
}
NR == FNR { next ; }
## a folder declared twice is named twice, and its second reading finds no part
FNR == 1 {
	partId = partOfFile[FILENAME] ; delete partOfFile[FILENAME]
	heldTier = ( partsRole == "" && ENVIRON["PARTS_TIER"] ~ /^tier-(owner|admin)$/ ? ENVIRON["PARTS_TIER"] : "" )
	productCount = split( projectProducts[partProjects[partId]], productList, " " )
	if ( heldTier == "" && partsRole == "" && productCount == 0 ) { heldTier = teamTier ; }
	for ( productIndex = 1 ; productIndex <= productCount ; productIndex++ ) {
		if ( partsRole != "" && partsRole != "product:" productList[productIndex] ) { continue ; }
		productTier = ( productList[productIndex] in ownTier ? ownTier[productList[productIndex]] : teamTier )
		if ( tierRank[productTier] > tierRank[heldTier] ) { heldTier = productTier ; }
	}
}
$1 == "about" && ( ( partId, $2 ) in openCalls ) && ! ( ( partId, $2 ) in aboutCalls ) && $3 != "" { aboutCalls[partId, $2] = $3 ; aboutOrder[++aboutCount] = partId SUBSEP $2 ; }
$1 == "syntax" && ( ( partId, $2 ) in aboutCalls ) {
	fieldCount = ( $3 ~ /^[A-Za-z0-9][A-Za-z0-9._\/-]*$/ && $3 !~ /\.\./ ? syntaxFields( ENVIRON["PARTS_SOURCE"] "/" partProjects[partId] "/" $3, $4, $5 ) : -1 )
	if ( fieldCount < 0 ) { print "portal parts: " partProjects[partId] ": " partId ": the syntax of " $2 " cannot be read: the call is not described" > "/dev/stderr" ; delete aboutCalls[partId, $2] ; next ; }
	for ( fieldIndex = 1 ; fieldIndex <= fieldCount ; fieldIndex++ ) {
		fieldNames[partId, $2, syntaxNames[fieldIndex]]
		fieldLines[partId, $2] = fieldLines[partId, $2] "field\t" partId "\t" $2 "\t" syntaxNames[fieldIndex] "\t" syntaxKinds[fieldIndex] "\t" syntaxNeeds[fieldIndex] "\t" syntaxOptions[fieldIndex] "\t" syntaxLabels[fieldIndex] "\n"
	}
}
$1 == "field" && ( ( partId, $2 ) in aboutCalls ) {
	if ( $3 !~ /^[A-Za-z][A-Za-z0-9-]*$/ || ( ( partId, $2, $3 ) in fieldNames ) || $4 !~ /^(text|long|number|flag|choice|several|moment)$/ || $5 !~ /^(required|optional)$/ || ( $4 == "choice" || $4 == "several" ) != ( $6 != "" ) || $7 == "" ) {
		print "portal parts: " partProjects[partId] ": " partId ": the field " $3 " of " $2 " is not declared right: passed over" > "/dev/stderr" ; next
	}
	fieldNames[partId, $2, $3] ; fieldLines[partId, $2] = fieldLines[partId, $2] "field\t" partId "\t" $2 "\t" $3 "\t" $4 "\t" $5 "\t" $6 "\t" $7 "\n"
}
$1 ~ /^(inbox|dashboard|directory)$/ && ( ( partId, $2 ) in openCalls ) && ! ( ( partId, $1 ) in shownCalls ) {
	if ( openCalls[partId, $2] != "read" ) { print "portal parts: " partProjects[partId] ": " partId ": the call " $2 " writes, so the " $1 " cannot use it: passed over" > "/dev/stderr" ; next ; }
	shownCalls[partId, $1] ; printf "%s\t%s\t%s\n", $1, partId, $2
}
$1 == "form" && ( ( partId, $2 ) in openCalls ) && ! ( ( partId, $2 ) in formCalls ) {
	if ( $3 !~ /^[A-Za-z0-9][A-Za-z0-9._\/-]*$/ || $3 ~ /\.\./ ) { print "portal parts: " partProjects[partId] ": " partId ": the form of " $2 " names no file of its project: passed over" > "/dev/stderr" ; next ; }
	formCalls[partId, $2] ; printf "form\t%s\t%s\t%s/%s\n", partId, $2, partProjects[partId], $3
}
partId == "" || ! ( $4 in tierRank ) || tierRank[heldTier] < tierRank[$4] { next ; }
$1 == "part" { partOpen[partId] = 1 ; printf "part\t%s\t%s\t%s\t%s\t%s\t%s\n", partId, partProjects[partId], partFolders[partId], heldTier, $3, $2 ; }
$1 == "call" && ( partId in partOpen ) && $2 ~ /^[a-z0-9-]+$/ && ( $3 == "read" || $3 == "write" ) { openCalls[partId, $2] = $3 ; printf "call\t%s\t%s\t%s\n", partId, $2, $3 ; }
END {
	for ( aboutIndex = 1 ; aboutIndex <= aboutCount ; aboutIndex++ ) {
		if ( ! ( aboutOrder[aboutIndex] in aboutCalls ) ) { continue ; }
		split( aboutOrder[aboutIndex], aboutPair, SUBSEP )
		printf "about\t%s\t%s\t%s\n%s", aboutPair[1], aboutPair[2], aboutCalls[aboutOrder[aboutIndex]], fieldLines[aboutOrder[aboutIndex]]
	}
}
