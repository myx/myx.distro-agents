## AgentsContactsKeywordAccess.awk -- what one person has, and the way it came. Takes on stdin the row `person <id> <tier> <scope tiers> <keywords>`, rows `projprod <project> <product>` and a row `layer <projects|directory|rig> <source> <file>` for each file that is an argument after it. A TAB between fields, a comma in lists.
## A file holds rows `<type>:<id> <title|meta|requires|provides|without> <text or keywords>`. One of a project may hold `feature <id> <tier or nobody> <giver> <title> <purpose>` and `former <feature id> <old id>` too.
## Gives `tier <team or scope> <tier>`, `held <project> <tier>`, `meta <text>`, `role <id> <title>`, `keyword <keyword>` and `feature <id> <open|shown|hidden> <project> <title> <purpose>`. ACCESS_ROLE, a role keyword, leaves out what only other roles give, and ends with 1 where the person does not hold it.
## With ACCESS_WHY, a keyword, it gives `way <keyword> <layer> <source> <holders>` for each way the keyword comes, `taken <keyword> <layer> <source> <holders>` for each way that is cut, by the last holder, and `state <id> <state> <word or default> <holders or tier>` for a feature.
BEGIN {
	FS = "\t"
	split( "tier-moot tier-contact tier-client tier-admin tier-owner", tierWords, " " )
	for ( tierNumber in tierWords ) { tierRank[tierWords[tierNumber]] = tierNumber + 0 ; }
	split( "projects directory rig", layerWords, " " )
	for ( layerNumber in layerWords ) { layerRank[layerWords[layerNumber]] = layerNumber + 0 ; }
	split( "hidden shown open", stateWords, " " )
	roleWanted = ENVIRON["ACCESS_ROLE"] ; whyWanted = ENVIRON["ACCESS_WHY"]
}
function addRow( rowHolder, rowLayer, rowField, rowText, rowSource,   rowPlace ) {
	rowPlace = rowHolder SUBSEP rowLayer SUBSEP ( ++rowCount[rowHolder, rowLayer] )
	rowFields[rowPlace] = rowField ; rowTexts[rowPlace] = rowText ; rowSources[rowPlace] = rowSource
	if ( rowLayer == 2 ) { replacedHolders[rowHolder] = 1 ; }
}
## 2 where the pattern is the text, 1 where it ends with a star and the text begins with it, else 0
function fitOf( fitText, fitPattern ) {
	if ( fitPattern == fitText ) { return 2 ; }
	return ( fitPattern ~ /\*$/ && substr( fitText, 1, length( fitPattern ) - 1 ) == substr( fitPattern, 1, length( fitPattern ) - 1 ) ) ;
}
## The entry of the person for the project, else the highest over its products, where an entry for a product counts before the tier of the team, else that of the team.
function heldAt( heldProject,   productCount, productList, productAt, productTier, heldTier ) {
	if ( heldProject in ownTiers ) { return ownTiers[heldProject] ; }
	productCount = split( projectProducts[heldProject], productList, " " )
	heldTier = ( productCount == 0 ? teamTier : "-" )
	for ( productAt = 1 ; productAt <= productCount ; productAt++ ) {
		productTier = ( productList[productAt] in ownTiers ? ownTiers[productList[productAt]] : teamTier )
		if ( tierRank[productTier] > tierRank[heldTier] ) { heldTier = productTier ; }
	}
	return heldTier ;
}
## `<state number> TAB <word or default> TAB <holders or tier>`. The person decides before the roles, and the most open role before the others. Within one: fewer steps, the later layer, the whole word before a star, then hide, show, open.
function stateOf( featureId,   idCount, idList, idAt, wayAt, wordState, wordFit, wordPattern, wordScore, groupName, groupScores, groupStates, groupWays, topGroup, topState, heldTier ) {
	idCount = split( featureId featureFormers[featureId], idList, " " )
	for ( wayAt = 1 ; wayAt <= wayCount ; wayAt++ ) {
		wordState = ( wayWords[wayAt] ~ /^feature:/ ? 3 : wayWords[wayAt] ~ /^show:feature:/ ? 2 : wayWords[wayAt] ~ /^hide:feature:/ ? 1 : 0 )
		if ( wordState == 0 ) { continue ; }
		wordPattern = substr( wayWords[wayAt], index( wayWords[wayAt], "feature:" ) + 8 ) ; wordFit = 0
		for ( idAt = 1 ; idAt <= idCount ; idAt++ ) { if ( fitOf( idList[idAt], wordPattern ) > wordFit ) { wordFit = fitOf( idList[idAt], wordPattern ) ; } }
		if ( wordFit == 0 ) { continue ; }
		wordScore = waySteps[wayAt] * 100 - wayLayers[wayAt] * 20 - wordFit * 10 + wordState ; groupName = wayGroups[wayAt]
		if ( ! ( groupName in groupScores ) || wordScore < groupScores[groupName] ) { groupScores[groupName] = wordScore ; groupStates[groupName] = wordState ; groupWays[groupName] = wayAt ; }
	}
	topGroup = "" ; topState = 0
	if ( "" in groupScores ) { topState = groupStates[""] ; }
	else { for ( groupName in groupScores ) { if ( groupStates[groupName] > topState || ( groupStates[groupName] == topState && groupName < topGroup ) ) { topState = groupStates[groupName] ; topGroup = groupName ; } } }
	if ( topState > 0 ) { return topState "\t" wayWords[groupWays[topGroup]] "\t" wayChains[groupWays[topGroup]] ; }
	heldTier = heldAt( featureProjects[featureId] )
	return ( featureDefaults[featureId] != "nobody" && tierRank[heldTier] >= tierRank[featureDefaults[featureId]] ? 3 : 1 ) "\tdefault:" featureDefaults[featureId] "\t" heldTier ;
}
NR == FNR && $1 == "person" {
	personHolder = "user:" $2 ; teamTier = $3 ; highestRank = tierRank[teamTier] + 0
	scopeCount = split( $4, scopeList, / *, */ )
	for ( scopeAt = 1 ; scopeAt <= scopeCount ; scopeAt++ ) {
		if ( split( scopeList[scopeAt], scopePair, "=" ) != 2 ) { continue ; }
		if ( ! ( scopePair[1] in ownTiers ) ) { scopeOrder[++ownCount] = scopePair[1] ; }
		ownTiers[scopePair[1]] = scopePair[2]
		if ( tierRank[scopePair[2]] > highestRank ) { highestRank = tierRank[scopePair[2]] ; }
	}
	addRow( personHolder, 3, "requires", $5, "contact" )
}
NR == FNR && $1 == "projprod" { projectProducts[$2] = projectProducts[$2] " " $3 ; if ( ! ( $2 in knownProjects ) ) { knownProjects[$2] = 1 ; projectOrder[++projectCount] = $2 ; } }
NR == FNR && $1 == "layer" { fileLayers[$4] = layerRank[$2] ; fileSources[$4] = $3 ; }
NR == FNR { next ; }
FNR == 1 { fileLayer = fileLayers[FILENAME] ; fileSource = fileSources[FILENAME] ; }
$1 ~ /^[a-z][a-z0-9-]*:/ {
	if ( $2 !~ /^(title|meta|requires|provides|without)$/ ) { print "access: " fileSource ": " $1 ": no such list: " $2 ": passed over" > "/dev/stderr" ; next ; }
	addRow( $1, fileLayer, $2, $3, fileSource )
}
$1 == "feature" && fileLayer == 1 {
	if ( $2 !~ /^[a-z0-9][a-z0-9-]*$/ || $3 !~ /^(nobody|tier-(moot|contact|client|admin|owner))$/ || $5 == "" ) { print "access: " fileSource ": the feature " $2 " is not declared right: passed over" > "/dev/stderr" ; next ; }
	if ( $2 in featureProjects ) { print "access: " fileSource ": the feature " $2 " is declared by " featureProjects[$2] " already: passed over" > "/dev/stderr" ; next ; }
	featureOrder[++featureCount] = $2 ; featureProjects[$2] = fileSource ; featureDefaults[$2] = $3 ; featureTitles[$2] = $5 ; featurePurposes[$2] = $6
	if ( ! ( fileSource in knownProjects ) ) { knownProjects[fileSource] = 1 ; projectOrder[++projectCount] = fileSource ; }
}
$1 == "former" && featureProjects[$2] == fileSource { featureFormers[$2] = featureFormers[$2] " " $3 ; }
END {
	## who holds tier-moot alone has no keyword
	if ( highestRank > 1 ) { queueHolders[++queueCount] = personHolder ; queueChains[1] = personHolder ; }
	for ( queueAt = 1 ; queueAt <= queueCount ; queueAt++ ) {
		atHolder = queueHolders[queueAt] ; atCuts = queueCuts[queueAt]
		## first what the holder takes away, for all that comes through it, then what it gives
		for ( cutPass = 1 ; cutPass >= 0 ; cutPass-- ) {
			for ( rowLayer = ( atHolder in replacedHolders ? 2 : 1 ) ; rowLayer <= 3 ; rowLayer++ ) {
				for ( rowNumber = 1 ; ( atHolder, rowLayer, rowNumber ) in rowFields ; rowNumber++ ) {
					rowField = rowFields[atHolder, rowLayer, rowNumber] ; rowText = rowTexts[atHolder, rowLayer, rowNumber] ; rowSource = rowSources[atHolder, rowLayer, rowNumber]
					if ( rowField == "title" ) { holderTitles[atHolder] = rowText ; }
					if ( rowField == "meta" && cutPass && queueAt == 1 ) { metaTexts[++metaCount] = rowText ; }
					if ( cutPass ? rowField != "without" : rowField != "requires" && rowField != "provides" ) { continue ; }
					wordCount = split( rowText, wordList, /[ ,]+/ )
					for ( wordAt = 1 ; wordAt <= wordCount ; wordAt++ ) {
						wordText = wordList[wordAt]
						if ( wordText == "" ) { continue ; }
						if ( cutPass ) {
							cutEntry = wordText "\t" layerWords[rowLayer] "\t" rowSource "\t" queueChains[queueAt]
							if ( index( atCuts "\n", "\n" cutEntry "\n" ) == 0 ) { atCuts = atCuts "\n" cutEntry ; }
							continue
						}
						cutCount = split( atCuts, cutList, "\n" )
						for ( cutAt = 1 ; cutAt <= cutCount ; cutAt++ ) { split( cutList[cutAt], cutParts, "\t" ) ; if ( fitOf( wordText, cutParts[1] ) ) { break ; } }
						if ( cutAt <= cutCount ) { takenWords[++takenCount] = wordText ; takenRows[takenCount] = substr( cutList[cutAt], length( cutParts[1] ) + 2 ) ; continue ; }
						## what comes through a role is of the first role on the way, or of the role that is asked for
						wordGroup = queueGroups[queueAt]
						if ( wordText ~ /^role:/ ) {
							if ( ! ( wordText in heldRoles ) ) { heldRoles[wordText] = 1 ; roleOrder[++roleCount] = wordText ; }
							if ( wordGroup == "" || wordText == roleWanted ) { wordGroup = wordText ; }
						}
						if ( roleWanted == "" || wordGroup == "" || wordGroup == roleWanted ) {
							wayWords[++wayCount] = wordText ; wayGroups[wayCount] = wordGroup ; waySteps[wayCount] = queueSteps[queueAt] + 1
							wayLayers[wayCount] = rowLayer ; waySources[wayCount] = rowSource ; wayChains[wayCount] = queueChains[queueAt]
						}
						if ( ( wordText, wordGroup, atCuts ) in seenStates ) { continue ; }
						seenStates[wordText, wordGroup, atCuts] = 1
						queueHolders[++queueCount] = wordText ; queueGroups[queueCount] = wordGroup ; queueCuts[queueCount] = atCuts ; queueSteps[queueCount] = queueSteps[queueAt] + 1 ; queueChains[queueCount] = queueChains[queueAt] " " wordText
					}
				}
			}
		}
	}
	if ( roleWanted != "" && ! ( roleWanted in heldRoles ) ) { exit 1 ; }
	if ( whyWanted != "" ) {
		featureWanted = ( whyWanted ~ /^feature:/ ? substr( whyWanted, 9 ) : "" )
		idCount = split( featureWanted featureFormers[featureWanted], idList, " " )
		for ( wayAt = 1 ; wayAt <= wayCount + takenCount ; wayAt++ ) {
			lineWord = ( wayAt <= wayCount ? wayWords[wayAt] : takenWords[wayAt - wayCount] )
			lineFits = ( lineWord == whyWanted )
			for ( idAt = 1 ; idAt <= idCount && lineWord ~ /^(show:|hide:)?feature:/ ; idAt++ ) { if ( fitOf( idList[idAt], substr( lineWord, index( lineWord, "feature:" ) + 8 ) ) ) { lineFits = 1 ; } }
			lineText = ( wayAt <= wayCount ? "way\t" lineWord "\t" layerWords[wayLayers[wayAt]] "\t" waySources[wayAt] "\t" wayChains[wayAt] : "taken\t" lineWord "\t" takenRows[wayAt - wayCount] )
			if ( lineFits && ! ( lineText in seenLines ) ) { seenLines[lineText] = 1 ; print lineText ; }
		}
		if ( featureWanted in featureProjects ) { stateText = stateOf( featureWanted ) ; print "state\t" featureWanted "\t" stateWords[substr( stateText, 1, 1 )] substr( stateText, 2 ) ; }
		exit 0
	}
	print "tier\tteam\t" teamTier
	for ( scopeAt = 1 ; scopeAt <= ownCount ; scopeAt++ ) { print "tier\t" scopeOrder[scopeAt] "\t" ownTiers[scopeOrder[scopeAt]] ; }
	for ( projectAt = 1 ; projectAt <= projectCount ; projectAt++ ) { print "held\t" projectOrder[projectAt] "\t" heldAt( projectOrder[projectAt] ) ; }
	for ( metaAt = 1 ; metaAt <= metaCount ; metaAt++ ) { print "meta\t" metaTexts[metaAt] ; }
	for ( roleAt = 1 ; roleAt <= roleCount ; roleAt++ ) { print "role\t" substr( roleOrder[roleAt], 6 ) "\t" ( roleOrder[roleAt] in holderTitles ? holderTitles[roleOrder[roleAt]] : substr( roleOrder[roleAt], 6 ) ) ; }
	for ( wayAt = 1 ; wayAt <= wayCount ; wayAt++ ) { if ( ! ( wayWords[wayAt] in seenLines ) ) { seenLines[wayWords[wayAt]] = 1 ; print "keyword\t" wayWords[wayAt] ; } }
	for ( featureAt = 1 ; featureAt <= featureCount ; featureAt++ ) {
		print "feature\t" featureOrder[featureAt] "\t" stateWords[substr( stateOf( featureOrder[featureAt] ), 1, 1 )] "\t" featureProjects[featureOrder[featureAt]] "\t" featureTitles[featureOrder[featureAt]] "\t" featurePurposes[featureOrder[featureAt]]
	}
}
