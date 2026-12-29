## AgentsContactsKeywordAccess.awk -- what one person has, and the way it came. Takes on stdin the row `person <id> <tier> <scope tiers> <keywords> <name>`, rows `projprod <project> <product>` and a row `layer <projects|limited|directory|rig> <source> <file>` for each file that is an argument after it. A TAB between fields, a comma in lists.
## A file of `limited` is one of `projects` whose rows count for its project’s own roles alone, and they bring its own features and roles alone.
## A file holds rows `<type>:<id> <title|meta|requires|provides|without> <text or keywords>`. One of a project may hold `feature <id> <tier, everyone or nobody> <giver> <title> <purpose>`, `keyword <keyword, or its start with a colon at the end> <kind> <one or many> <giver> <title>` and `former <feature id> <old id>` too.
## Gives `tier <team or scope> <tier>`, `held <project> <tier>`, `meta <text>`, `role <id> <title>`, `keyword <keyword>` and `feature <id> <open|shown|hidden> <project> <title> <purpose>`. `held` is `-` for a project outside the role.
## A feature of `everyone` is open in each role until a keyword hides it. Without ACCESS_ROLE a row `hides <-, product or role:<id>> <feature id>` names each such feature that is not open in the whole rig, in the role of any product, or in that role.
## ACCESS_ROLE, a role keyword, leaves out what only other roles give, and ends with 1 where the person does not hold it. As `product:<id>` it leaves out what any role gives, and every project that has not this product.
## With ACCESS_WHY, a keyword, it gives `way <keyword> <layer> <source> <holders>` for each way the keyword comes, `taken <keyword> <layer> <source> <holders>` for each way that is cut, by the last holder, and `state <id> <state> <word or default> <holders or tier>` for a feature.
## With ACCESS_GIVER, a keyword, and no person it gives `giver <keyword> <tier>` alone: the lowest tier that may give it, over all it brings.
## With ACCESS_HOLDERS, a keyword or its start with a colon at the end, and a row `person` for everyone it gives `holder <id> <name> <keyword> <layer> <source> <holders>` alone, for each way each of them has it. A feature is had by a star that names it too.
## With ACCESS_SEEN_BY, the tier of one who looks at the person, a feature that a keyword opens and that this tier may not give is `shown`. Such a keyword is left out, with each role that brings it, and what hides or shows a feature stays.
## With ACCESS_CHANGE, give or take, and ACCESS_WORD, a keyword, it gives `change <feature|role|keyword> <id> <before> <after> <title> <purpose>` alone, for all that would be otherwise for the person once the keyword is given or taken: the state of a feature, `held` or `-` for the others. The keyword itself is not among them.
## With ACCESS_CARD it gives every `way` and `taken` first, and all of the above with the word that decides on a feature and its holders after the purpose. Last a row `offer <keyword> <kind> <one or many> <title>` for each feature, role and keyword the projects declare.
BEGIN {
	FS = "\t"
	split( "tier-moot tier-contact tier-client tier-admin tier-owner", tierWords, " " )
	for ( tierNumber in tierWords ) { tierRank[tierWords[tierNumber]] = tierNumber + 0 ; }
	split( "projects directory rig", layerWords, " " )
	for ( layerNumber in layerWords ) { layerRank[layerWords[layerNumber]] = layerNumber + 0 ; }
	layerRank["limited"] = layerRank["projects"]
	split( "hidden shown open", stateWords, " " )
	roleWanted = ENVIRON["ACCESS_ROLE"] ; whyWanted = ENVIRON["ACCESS_WHY"] ; groupWanted = ( roleWanted ~ /^role:/ ? "" : roleWanted ) ; giverWanted = ENVIRON["ACCESS_GIVER"] ; cardWanted = ENVIRON["ACCESS_CARD"] ; holdersWanted = ENVIRON["ACCESS_HOLDERS"] ; seenRank = tierRank[ENVIRON["ACCESS_SEEN_BY"]] + 0 ;
}
function addRow( rowHolder, rowLayer, rowField, rowText, rowSource,   rowPlace ) {
	rowPlace = rowHolder SUBSEP rowLayer SUBSEP ( ++rowCount[rowHolder, rowLayer] )
	rowFields[rowPlace] = rowField ; rowTexts[rowPlace] = rowText ; rowSources[rowPlace] = rowSource
	if ( rowHolder ~ /^role:/ && ! ( rowHolder in roleTitles ) ) { offeredRoles[++offeredCount] = rowHolder ; roleTitles[rowHolder] = substr( rowHolder, 6 ) ; }
	if ( rowField == "title" ) { roleTitles[rowHolder] = rowText ; }
	if ( rowLayer == 2 ) { replacedHolders[rowHolder] = 1 ; }
	return rowPlace
}
function addKeyword( addWord, addKind, addMany, addGiver, addTitle, addSource,   addRank ) {
	if ( ! ( addWord in keywordGivers ) ) { offeredWords = offeredWords "offer\t" addWord "\t" addKind "\t" addMany "\t" addTitle "\n" ; }
	addRank = ( addGiver in tierRank ? tierRank[addGiver] : tierRank["tier-owner"] )
	if ( ( addWord in keywordGivers ) && keywordGivers[addWord] != addRank ) { print "access: " addSource ": the keyword " addWord " has another giver already: the stricter counts" > "/dev/stderr" ; }
	if ( addRank > keywordGivers[addWord] ) { keywordGivers[addWord] = addRank ; }
}
## A project’s own word: a feature it declares, or a role it names as a holder before any other does. None with a star, and no start of words.
function ownWord( ownText, ownSource,   ownFeature ) {
	if ( ownText ~ /\*|:$/ ) { return 0 ; }
	if ( ownText ~ /^role:/ ) { return ( ( ownText in roleOwners ) && roleOwners[ownText] == ownSource ) ; }
	ownFeature = substr( ownText, index( ownText, "feature:" ) + 8 )
	return ( ownText ~ /^(show:|hide:)?feature:/ && ( ownFeature in featureProjects ) && featureProjects[ownFeature] == ownSource ) ;
}
## 2 where the pattern is the text, 1 where it ends with a star and the text begins with it, else 0
function fitOf( fitText, fitPattern ) {
	if ( fitPattern == fitText ) { return 2 ; }
	return ( fitPattern ~ /\*$/ && substr( fitText, 1, length( fitPattern ) - 1 ) == substr( fitPattern, 1, length( fitPattern ) - 1 ) ) ;
}
## The entry of the person for the project, else the highest over its products, where an entry for a product counts before the tier of the team, else that of the team. In the role of a product that one alone counts.
function heldAt( heldProject,   isConcerned, productCount, productList, productAt, productTier, heldTier ) {
	productCount = split( projectProducts[heldProject], productList, " " ) ; isConcerned = ( groupWanted == "" )
	heldTier = ( isConcerned && productCount == 0 ? teamTier : "-" )
	for ( productAt = 1 ; productAt <= productCount ; productAt++ ) {
		if ( groupWanted != "" && groupWanted != "product:" productList[productAt] ) { continue ; }
		isConcerned = 1
		productTier = ( productList[productAt] in ownTiers ? ownTiers[productList[productAt]] : teamTier )
		if ( tierRank[productTier] > tierRank[heldTier] ) { heldTier = productTier ; }
	}
	return ( isConcerned && heldProject in ownTiers ? ownTiers[heldProject] : heldTier ) ;
}
## `<state number> TAB <word or default> TAB <holders or tier>`. The person decides before the roles, and the most open role before the others. Within one: fewer steps, the later layer, the whole word before a star, then hide, show, open.
function stateOf( featureId,   idCount, idList, idAt, wayAt, wordState, wordFit, wordPattern, wordScore, groupName, groupScores, groupStates, groupWays, topGroup, topState, heldTier ) {
	if ( groupWanted != "" && featureDefaults[featureId] != "everyone" && heldAt( featureProjects[featureId] ) == "-" ) { return "1\tdefault:" featureDefaults[featureId] "\t-" ; }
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
	if ( topState == 3 && seenRank > 0 && featureGivers[featureId] > seenRank ) { topState = 2 ; }
	if ( topState > 0 ) { return topState "\t" wayWords[groupWays[topGroup]] "\t" wayChains[groupWays[topGroup]] ; }
	heldTier = heldAt( featureProjects[featureId] )
	return ( featureDefaults[featureId] == "everyone" || ( featureDefaults[featureId] != "nobody" && tierRank[heldTier] >= tierRank[featureDefaults[featureId]] ) ? 3 : 1 ) "\tdefault:" featureDefaults[featureId] "\t" heldTier ;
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
	## who holds tier-moot alone has no keyword
	if ( highestRank > 1 ) { peopleList[++peopleCount] = personHolder ; peopleNames[peopleCount] = $6 ; }
}
NR == FNR && $1 == "projprod" { projectProducts[$2] = projectProducts[$2] " " $3 ; if ( ! ( $2 in knownProjects ) ) { knownProjects[$2] = 1 ; projectOrder[++projectCount] = $2 ; } }
NR == FNR && $1 == "layer" { fileLayers[$4] = layerRank[$2] ; fileLimits[$4] = ( $2 == "limited" ) ; fileSources[$4] = $3 ; if ( layerRank[$2] == 1 && ! ( $3 in knownProjects ) ) { knownProjects[$3] = 1 ; projectOrder[++projectCount] = $3 ; } }
NR == FNR { next ; }
FNR == 1 { fileLayer = fileLayers[FILENAME] ; fileSource = fileSources[FILENAME] ; fileLimited = fileLimits[FILENAME] ; }
$1 ~ /^[a-z][a-z0-9-]*:/ {
	if ( $2 !~ /^(title|meta|requires|provides|without)$/ ) { print "access: " fileSource ": " $1 ": no such list: " $2 ": passed over" > "/dev/stderr" ; next ; }
	if ( fileLayer == 1 && $1 ~ /^role:/ && ! ( $1 in roleOwners ) ) { roleOwners[$1] = fileSource ; }
	if ( fileLimited && ! ( ( $1 in roleOwners ) && roleOwners[$1] == fileSource ) ) { print "access: " fileSource ": the row " $1 " " $2 ": passed over" > "/dev/stderr" ; next ; }
	rowPlaced = addRow( $1, fileLayer, $2, $3, fileSource )
	## its words are judged when every file is read
	if ( fileLimited && $2 ~ /^(requires|provides|without)$/ ) { limitedPlaces[++limitedCount] = rowPlaced ; }
}
$1 == "feature" && fileLayer == 1 {
	if ( $2 !~ /^[a-z0-9][a-z0-9-]*$/ || $3 !~ /^(nobody|everyone|tier-(moot|contact|client|admin|owner))$/ || $5 == "" ) { print "access: " fileSource ": the feature " $2 " is not declared right: passed over" > "/dev/stderr" ; next ; }
	rowGiver = ( $4 in tierRank ? tierRank[$4] : tierRank["tier-owner"] ) ; if ( rowGiver > featureGivers[$2] && ! ( fileLimited && ( $2 in featureProjects ) ) ) { featureGivers[$2] = rowGiver ; }
	if ( $2 in featureProjects ) { print "access: " fileSource ": the feature " $2 " is declared by " featureProjects[$2] " already: passed over" > "/dev/stderr" ; next ; }
	featureOrder[++featureCount] = $2 ; featureProjects[$2] = fileSource ; featureDefaults[$2] = $3 ; featureTitles[$2] = $5 ; featurePurposes[$2] = $6
	if ( $3 == "everyone" ) { everyoneList[++everyoneCount] = $2 ; }
}
$1 == "former" && featureProjects[$2] == fileSource { if ( fileLimited ) { limitedFormers[++limitedFormerCount] = $2 "\t" $3 ; } else { featureFormers[$2] = featureFormers[$2] " " $3 ; } }
$1 == "keyword" && fileLayer == 1 {
	if ( fileLimited ) { limitedKeywords[++limitedKeywordCount] = fileSource "\t" $0 ; } else { addKeyword( $2, $3, $4, $5, $6, fileSource ) ; }
}
## Every way from one holder, into the tables way… and taken…. None from no holder.
function walkWays( startHolder,   queueCount, queueAt, queueHolders, queueGroups, queueCuts, queueSteps, queueChains, seenStates, atHolder, atCuts, cutPass, cutCount, cutList, cutAt, cutParts, rowLayer, rowNumber, rowField, rowText, rowSource, wordCount, wordList, wordAt, wordText, wordGroup ) {
	wayCount = 0 ; takenCount = 0 ; queueCount = ( startHolder != "" ) ; queueHolders[1] = startHolder ; queueChains[1] = startHolder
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
							## a word is cut once on a way, so a circle comes back to a state it had and ends
							if ( index( atCuts, "\n" wordText "\t" ) == 0 ) { atCuts = atCuts "\n" wordText "\t" layerWords[rowLayer] "\t" rowSource "\t" queueChains[queueAt] ; }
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
							wayLayers[wayCount] = rowLayer ; waySources[wayCount] = rowSource ; wayChains[wayCount] = queueChains[queueAt] ; bringsWords[atHolder] = 1 ;
						}
						if ( ( wordText, wordGroup, atCuts ) in seenStates ) { continue ; }
						seenStates[wordText, wordGroup, atCuts] = 1
						queueHolders[++queueCount] = wordText ; queueGroups[queueCount] = wordGroup ; queueCuts[queueCount] = atCuts ; queueSteps[queueCount] = queueSteps[queueAt] + 1 ; queueChains[queueCount] = queueChains[queueAt] " " wordText
					}
				}
			}
		}
	}
}
## The lowest tier that may give the word itself, without what it brings. A holder is judged by what it brings, and a word that nobody knows is the owner’s.
function giverOf( givenText,   givenRank, givenStart, givenAt, idCount, idList, idAt ) {
	givenRank = ( givenText ~ /^feature:.*\*$/ ? tierRank["tier-owner"] : 0 )
	for ( givenStart in keywordGivers ) {
		if ( ( givenStart == givenText || ( givenStart ~ /:$/ && index( givenText, givenStart ) == 1 ) ) && keywordGivers[givenStart] > givenRank ) { givenRank = keywordGivers[givenStart] ; }
	}
	for ( givenAt = 1 ; givenAt <= featureCount && givenText ~ /^(show:|hide:)?feature:/ ; givenAt++ ) {
		idCount = split( featureOrder[givenAt] featureFormers[featureOrder[givenAt]], idList, " " )
		for ( idAt = 1 ; idAt <= idCount ; idAt++ ) { if ( fitOf( idList[idAt], substr( givenText, index( givenText, "feature:" ) + 8 ) ) && featureGivers[featureOrder[givenAt]] > givenRank ) { givenRank = featureGivers[featureOrder[givenAt]] ; } }
	}
	return ( givenRank == 0 && ! ( givenText in bringsWords ) ? tierRank["tier-owner"] : givenRank ) ;
}
END {
	for ( limitedAt = 1 ; limitedAt <= limitedCount ; limitedAt++ ) {
		limitedPlace = limitedPlaces[limitedAt] ; split( limitedPlace, placeParts, SUBSEP ) ; keptText = ""
		limitedWords = split( rowTexts[limitedPlace], limitedList, /[ ,]+/ )
		for ( wordAt = 1 ; wordAt <= limitedWords ; wordAt++ ) {
			if ( limitedList[wordAt] == "" ) { continue ; }
			if ( ownWord( limitedList[wordAt], rowSources[limitedPlace] ) ) { keptText = keptText " " limitedList[wordAt] ; }
			else { print "access: " rowSources[limitedPlace] ": " placeParts[1] " " rowFields[limitedPlace] " " limitedList[wordAt] ": passed over" > "/dev/stderr" ; }
		}
		rowTexts[limitedPlace] = keptText
	}
	## an old id that is a feature of today is no old id of its own
	for ( limitedAt = 1 ; limitedAt <= limitedFormerCount ; limitedAt++ ) {
		split( limitedFormers[limitedAt], formerParts, "\t" )
		if ( formerParts[2] in featureProjects ) { print "access: " featureProjects[formerParts[1]] ": the former id " formerParts[2] ": passed over" > "/dev/stderr" ; }
		else { featureFormers[formerParts[1]] = featureFormers[formerParts[1]] " " formerParts[2] ; }
	}
	for ( limitedAt = 1 ; limitedAt <= limitedKeywordCount ; limitedAt++ ) {
		split( limitedKeywords[limitedAt], keywordParts, "\t" )
		if ( ownWord( keywordParts[3], keywordParts[1] ) ) { addKeyword( keywordParts[3], keywordParts[4], keywordParts[5], keywordParts[6], keywordParts[7], keywordParts[1] ) ; }
		else { print "access: " keywordParts[1] ": the keyword " keywordParts[3] ": passed over" > "/dev/stderr" ; }
	}
	if ( holdersWanted != "" ) {
		idCount = split( holdersWanted ~ /^feature:/ ? substr( holdersWanted, 9 ) featureFormers[substr( holdersWanted, 9 )] : "", idList, " " )
		for ( personAt = 1 ; personAt <= peopleCount ; personAt++ ) {
			walkWays( peopleList[personAt] )
			for ( wayAt = 1 ; wayAt <= wayCount ; wayAt++ ) {
				lineFits = ( wayWords[wayAt] == holdersWanted || ( holdersWanted ~ /:$/ && index( wayWords[wayAt], holdersWanted ) == 1 ) )
				for ( idAt = 1 ; idAt <= idCount && wayWords[wayAt] ~ /^feature:/ ; idAt++ ) { if ( fitOf( idList[idAt], substr( wayWords[wayAt], 9 ) ) ) { lineFits = 1 ; } }
				if ( ! lineFits ) { continue ; }
				lineText = "holder\t" substr( peopleList[personAt], 6 ) "\t" peopleNames[personAt] "\t" wayWords[wayAt] "\t" layerWords[wayLayers[wayAt]] "\t" waySources[wayAt] "\t" wayChains[wayAt]
				if ( ! ( lineText in seenLines ) ) { seenLines[lineText] = 1 ; print lineText ; }
			}
		}
		exit 0
	}
	if ( ENVIRON["ACCESS_CHANGE"] != "" ) {
		changeWord = ENVIRON["ACCESS_WORD"] ; changeHolder = peopleList[1] ; sub( /^user:role:/, "role:", changeHolder )
		for ( changePass = 1 ; changePass <= 2 ; changePass++ ) {
			walkWays( peopleList[1] )
			for ( featureAt = 1 ; featureAt <= featureCount ; featureAt++ ) { changeStates[changePass, featureAt] = substr( stateOf( featureOrder[featureAt] ), 1, 1 ) ; }
			for ( wayAt = 1 ; wayAt <= wayCount ; wayAt++ ) {
				if ( wayWords[wayAt] == changeWord || wayWords[wayAt] ~ /^(show:|hide:)?feature:/ ) { continue ; }
				if ( ! ( wayWords[wayAt] in changeKnown ) ) { changeKnown[wayWords[wayAt]] = 1 ; changeOrder[++changeCount] = wayWords[wayAt] ; }
				changeHeld[changePass, wayWords[wayAt]] = 1
			}
			if ( changePass == 2 ) { break ; }
			if ( ENVIRON["ACCESS_CHANGE"] == "give" ) { addRow( changeHolder, 3, "requires", changeWord, "contact" ) ; continue ; }
			for ( rowNumber = 1 ; ( changeHolder, 3, rowNumber ) in rowFields ; rowNumber++ ) {
				if ( rowFields[changeHolder, 3, rowNumber] != "requires" ) { continue ; }
				wordCount = split( rowTexts[changeHolder, 3, rowNumber], wordList, /[ ,]+/ ) ; keptText = ""
				for ( wordAt = 1 ; wordAt <= wordCount ; wordAt++ ) { if ( wordList[wordAt] != changeWord ) { keptText = keptText " " wordList[wordAt] ; } }
				rowTexts[changeHolder, 3, rowNumber] = keptText
			}
		}
		for ( featureAt = 1 ; featureAt <= featureCount ; featureAt++ ) {
			if ( changeStates[1, featureAt] != changeStates[2, featureAt] ) { print "change\tfeature\t" featureOrder[featureAt] "\t" stateWords[changeStates[1, featureAt]] "\t" stateWords[changeStates[2, featureAt]] "\t" featureTitles[featureOrder[featureAt]] "\t" featurePurposes[featureOrder[featureAt]] ; }
		}
		for ( changeAt = 1 ; changeAt <= changeCount ; changeAt++ ) {
			wordText = changeOrder[changeAt]
			if ( ( ( 1, wordText ) in changeHeld ) != ( ( 2, wordText ) in changeHeld ) ) { print "change\t" ( wordText ~ /^role:/ ? "role" : "keyword" ) "\t" wordText "\t" ( ( 1, wordText ) in changeHeld ? "held\t-" : "-\theld" ) "\t" ( wordText in roleTitles ? roleTitles[wordText] : wordText ) "\t" ; }
		}
		exit 0
	}
	walkWays( giverWanted != "" ? giverWanted : peopleList[1] )
	if ( giverWanted != "" ) {
		wayWords[0] = giverWanted
		for ( wayAt = 0 ; wayAt <= wayCount ; wayAt++ ) { wordRank = giverOf( wayWords[wayAt] ) ; if ( wordRank > giverRank ) { giverRank = wordRank ; } }
		print "giver\t" giverWanted "\t" tierWords[giverRank] ; exit 0
	}
	if ( roleWanted ~ /^role:/ && ! ( roleWanted in heldRoles ) ) { exit 1 ; }
	if ( whyWanted != "" || cardWanted ) {
		featureWanted = ( whyWanted ~ /^feature:/ ? substr( whyWanted, 9 ) : "" )
		idCount = split( featureWanted featureFormers[featureWanted], idList, " " )
		for ( wayAt = 1 ; wayAt <= wayCount + takenCount ; wayAt++ ) {
			lineWord = ( wayAt <= wayCount ? wayWords[wayAt] : takenWords[wayAt - wayCount] )
			lineFits = ( cardWanted || lineWord == whyWanted )
			for ( idAt = 1 ; idAt <= idCount && lineWord ~ /^(show:|hide:)?feature:/ ; idAt++ ) { if ( fitOf( idList[idAt], substr( lineWord, index( lineWord, "feature:" ) + 8 ) ) ) { lineFits = 1 ; } }
			lineText = ( wayAt <= wayCount ? "way\t" lineWord "\t" layerWords[wayLayers[wayAt]] "\t" waySources[wayAt] "\t" wayChains[wayAt] : "taken\t" lineWord "\t" takenRows[wayAt - wayCount] )
			if ( lineFits && ! ( lineText in seenLines ) ) { seenLines[lineText] = 1 ; print lineText ; }
		}
		if ( featureWanted in featureProjects ) { stateText = stateOf( featureWanted ) ; print "state\t" featureWanted "\t" stateWords[substr( stateText, 1, 1 )] substr( stateText, 2 ) ; }
		if ( ! cardWanted ) { exit 0 ; }
	}
	print "tier\tteam\t" teamTier
	for ( scopeAt = 1 ; scopeAt <= ownCount ; scopeAt++ ) { print "tier\t" scopeOrder[scopeAt] "\t" ownTiers[scopeOrder[scopeAt]] ; }
	for ( projectAt = 1 ; projectAt <= projectCount ; projectAt++ ) { print "held\t" projectOrder[projectAt] "\t" heldAt( projectOrder[projectAt] ) ; }
	for ( metaAt = 1 ; metaAt <= metaCount ; metaAt++ ) { print "meta\t" metaTexts[metaAt] ; }
	for ( roleAt = 1 ; roleAt <= roleCount ; roleAt++ ) { print "role\t" substr( roleOrder[roleAt], 6 ) "\t" ( roleOrder[roleAt] in holderTitles ? holderTitles[roleOrder[roleAt]] : substr( roleOrder[roleAt], 6 ) ) ; }
	for ( wayAt = 1 ; seenRank > 0 && wayAt <= wayCount ; wayAt++ ) {
		if ( giverOf( wayWords[wayAt] ) <= seenRank ) { continue ; }
		chainCount = split( wayChains[wayAt] " " wayWords[wayAt], chainList, " " )
		for ( chainAt = 1 ; chainAt <= chainCount ; chainAt++ ) { if ( chainList[chainAt] !~ /^(show|hide):/ ) { seenLines[chainList[chainAt]] = 1 ; } }
	}
	for ( wayAt = 1 ; wayAt <= wayCount ; wayAt++ ) { if ( ! ( wayWords[wayAt] in seenLines ) ) { seenLines[wayWords[wayAt]] = 1 ; print "keyword\t" wayWords[wayAt] ; } }
	for ( featureAt = 1 ; featureAt <= featureCount ; featureAt++ ) {
		stateText = stateOf( featureOrder[featureAt] )
		print "feature\t" featureOrder[featureAt] "\t" stateWords[substr( stateText, 1, 1 )] "\t" featureProjects[featureOrder[featureAt]] "\t" featureTitles[featureOrder[featureAt]] "\t" featurePurposes[featureOrder[featureAt]] ( cardWanted ? substr( stateText, 2 ) : "" )
	}
	## it walks anew for each role, so nothing below reads the ways
	for ( roleAt = 0 ; everyoneCount > 0 && ENVIRON["ACCESS_ROLE"] == "" && roleAt <= roleCount + 1 ; roleAt++ ) {
		roleWanted = ( roleAt == 0 ? "" : roleAt > roleCount ? "product" : roleOrder[roleAt] )
		walkWays( peopleList[1] )
		for ( featureAt = 1 ; featureAt <= everyoneCount ; featureAt++ ) { if ( stateOf( everyoneList[featureAt] ) !~ /^3/ ) { print "hides\t" ( roleAt == 0 ? "-" : roleWanted ) "\t" everyoneList[featureAt] ; } }
	}
	if ( ! cardWanted ) { exit 0 ; }
	for ( featureAt = 1 ; featureAt <= featureCount ; featureAt++ ) { print "offer\tfeature:" featureOrder[featureAt] "\tfeature\tone\t" featureTitles[featureOrder[featureAt]] ; }
	for ( roleAt = 1 ; roleAt <= offeredCount ; roleAt++ ) { print "offer\t" offeredRoles[roleAt] "\trole\tone\t" roleTitles[offeredRoles[roleAt]] ; }
	printf "%s", offeredWords
}
