## AgentsRigPortalModel.awk -- the rows AgentsRigPortalModel.sh reads, as the one JSON object of the rig portal's model. Use as `LC_ALL=C awk -f AgentsRigJsonEmit.awk -f AgentsRigPortalModel.awk`, with MMDAPP in the environment.
## A person sees the groups they are a member of, so who stands in `members` decides who sees what:
##   groups   the workspace, each product and each organisation: {id, kind, name}
##   members  {group, account, kind, name, tier, note}. A contact stands in its organisation; in a product where its tier for that product is tier-client or higher; in the workspace where its team tier is tier-admin or higher.
##            For a product its own entry counts, even where it is lower than the team tier. A team member stands in the workspace, and in a product where it has a run in a session of it. `note` of a contact is `suspended` where it is, and nothing waits for one who is.
##   links    {group, device, name}: a session, in the workspace and in each product it records
##   status   {device, state, member, members, started, chapter, waiting, pause, control}: one a session. `pause` is `asked` where a pause of the session is set and its runs still go on, `held` where they hold, and else empty. `control` is `gone` where the session goes on and no control thread watches its runs, and else empty
##   inbox    {id, account, kind, name, note, device, since, item}: what waits for one contact, in no order. `item` is the board item of a question to the human-owner, and empty for every other entry: names of items are the team's own words. A question to the human-owner, and a session that waits for its acceptance, wait for every contact at tier-owner.
##            A limited project that waits for its approval, or changed since, is an entry of kind `project` for each owner of the team: its name in `name`, `waiting` or `changed` in `note`. An ID holds no slash, so the one of the name is a colon there.
##   notices  {id}: what holds for the whole rig. `team-disabled` stands while the team services are disabled on this host
##   addresses {address}: each address a contact holds. The API compares with them, and sends them to nobody
BEGIN {
	FS = "\t"
	split( "tier-moot tier-contact tier-client tier-admin tier-owner", tierWords, " " )
	for ( tierNumber in tierWords ) { tierRank[tierWords[tierNumber]] = tierNumber + 0 ; }
	placeCount = split( ENVIRON["MMDAPP"], placeList, "/" )
	addGroup( "workspace", "workspace", placeList[placeCount] )
}
function addGroup( groupId, groupKind, groupName ) { groupIds[++groupCount] = groupId ; groupKinds[groupCount] = groupKind ; groupNames[groupCount] = groupName ; }
function addMember( groupId, accountId, memberKind, memberName, memberTier, memberNote ) {
	if ( memberSeen[groupId, accountId]++ ) { return ; }
	memberCount++ ; memberGroups[memberCount] = groupId ; memberAccounts[memberCount] = accountId ; memberKinds[memberCount] = memberKind
	memberNames[memberCount] = memberName ; memberTiers[memberCount] = memberTier ; memberNotes[memberCount] = memberNote
}
function addWaiting( entryId, accountId, entryKind, entryName, entryNote, entryDevice, entrySince, entryItem ) {
	waitCount++ ; waitIds[waitCount] = entryId ; waitAccounts[waitCount] = accountId ; waitKinds[waitCount] = entryKind ; waitNames[waitCount] = entryName
	waitNotes[waitCount] = entryNote ; waitDevices[waitCount] = entryDevice ; waitSinces[waitCount] = entrySince ; waitItems[waitCount] = entryItem
}
## A registry writes a blank as `_`, and nothing as `-`.
function plainText( fieldText ) { if ( fieldText == "-" ) { return "" ; } gsub( "_", " ", fieldText ) ; return fieldText ; }
## `fieldNames` and the values, as one JSON object of texts.
function emitObject( fieldNames, fieldValues,   nameList, nameCount, nameIndex ) {
	nameCount = split( fieldNames, nameList, " " )
	for ( nameIndex = 1 ; nameIndex <= nameCount ; nameIndex++ ) {
		printf "%s\"%s\":\"", ( nameIndex == 1 ? "{" : "," ), nameList[nameIndex]
		emitText( fieldValues[nameIndex] )
		printf "\""
	}
	printf "}"
}

$1 == "contact" { contactIds[++contactCount] = $2 ; contactName[$2] = $3 ; contactOrg[$2] = $4 ; contactScopes[$2] = $7 ; contactTier[$2] = ( $9 in tierRank ? $9 : "tier-moot" ) ; contactNote[$2] = ( $10 == "suspended" ? "suspended" : "" ) ; next ; }
$1 == "address" { addressTexts[++addressCount] = $2 ; next ; }
$1 == "organisation" { addGroup( "organisation:" $2, "organisation", $3 ) ; next ; }
$1 == "product" { productIds[++productCount] = $2 ; addGroup( "product:" $2, "product", $3 ) ; next ; }
index( $1, "SESSION: " ) == 1 { sessionProducts[$2] = ( $3 == "-" ? "" : $3 ) ; next ; }
$1 == "access-project" { if ( $3 != "approved" ) { projectNames[++projectCount] = $2 ; projectStates[projectCount] = $3 ; } ; next ; }
$1 == "pause" { sessionPaused[$2] = 1 ; next ; }
$1 == "notice" { noticeIds[++noticeCount] = $2 ; next ; }
$1 == "member" { addMember( "workspace", "member:" $2, "member", $2, "", ( $11 == "running" ? "running" : "" ) ) ; next ; }
$1 == "session" {
	sessionIds[++sessionCount] = $2 ; sessionName[$2] = plainText( $3 ) ; sessionState[$2] = $4 ; sessionStarted[$2] = plainText( $5 ) ; sessionChapter[$2] = plainText( $15 ) ; sessionControl[$2] = $11
	next
}
$1 == "run" && $4 != "-" {
	if ( ! runSeen[$2, $4]++ ) { sessionMembers[$2] = sessionMembers[$2] ( sessionMembers[$2] == "" ? "" : ", " ) $4 ; }
	if ( ! ( $2 in sessionFounder ) ) { sessionFounder[$2] = $4 ; }
	next
}
## a question is a block of `<name>: <text>` lines, and its last one is the question itself
index( $0, "PENDING-REPLY: " ) == 1 { split( "", askField ) ; askField["id"] = substr( $0, 16 ) ; next ; }
"id" in askField && match( $0, /^[a-z-]+: / ) {
	askField[substr( $0, 1, RLENGTH - 2 )] = substr( $0, RLENGTH + 1 )
	if ( index( $0, "question: " ) != 1 ) { next ; }
	askCount++ ; askIds[askCount] = askField["id"] ; askTexts[askCount] = askField["question"] ; askAddressees[askCount] = askField["address-to"] ; askOwners[askCount] = askField["owner"]
	askSessions[askCount] = askField["session-id"] ; askSinces[askCount] = askField["asked-at"] ; askKinds[askCount] = askField["kind"] ; askItems[askCount] = askField["item"] ; askWaiting[askField["session-id"]]++
	if ( askField["kind"] == "review" && askField["address-to"] == "human-owner" ) { reviewAsked[askField["session-id"]] = 1 ; }
	split( "", askField )
}

END {
	for ( contactIndex = 1 ; contactIndex <= contactCount ; contactIndex++ ) {
		contactId = contactIds[contactIndex] ; teamTier = contactTier[contactId]
		if ( contactOrg[contactId] != "-" && contactOrg[contactId] != "" ) { addMember( "organisation:" contactOrg[contactId], contactId, "contact", contactName[contactId], teamTier, contactNote[contactId] ) ; }
		if ( tierRank[teamTier] >= tierRank["tier-admin"] ) { addMember( "workspace", contactId, "contact", contactName[contactId], teamTier, contactNote[contactId] ) ; }
		if ( teamTier == "tier-owner" && contactNote[contactId] == "" ) { ownerIds[++ownerCount] = contactId ; }
		scopeCount = split( contactScopes[contactId], scopeEntries, "," ) ; split( "", ownTier )
		for ( scopeIndex = 1 ; scopeIndex <= scopeCount ; scopeIndex++ ) { if ( split( scopeEntries[scopeIndex], scopePair, "=" ) == 2 ) { ownTier[scopePair[1]] = scopePair[2] ; } ; }
		for ( productIndex = 1 ; productIndex <= productCount ; productIndex++ ) {
			productTier = ( productIds[productIndex] in ownTier ? ownTier[productIds[productIndex]] : teamTier )
			if ( tierRank[productTier] >= tierRank["tier-client"] ) { addMember( "product:" productIds[productIndex], contactId, "contact", contactName[contactId], productTier, contactNote[contactId] ) ; }
		}
	}
	printf "{\"links\":["
	for ( sessionIndex = 1 ; sessionIndex <= sessionCount ; sessionIndex++ ) {
		sessionId = sessionIds[sessionIndex]
		placeCount = split( "workspace" ( sessionProducts[sessionId] == "" ? "" : "," sessionProducts[sessionId] ), placeList, "," )
		for ( placeIndex = 1 ; placeIndex <= placeCount ; placeIndex++ ) {
			objectValues[1] = ( placeIndex == 1 ? "workspace" : "product:" placeList[placeIndex] ) ; objectValues[2] = sessionId ; objectValues[3] = ( sessionName[sessionId] == "" ? sessionId : sessionName[sessionId] )
			if ( linkCount++ ) { printf "," ; }
			emitObject( "group device name", objectValues )
			if ( placeIndex > 1 ) {
				runCount = split( sessionMembers[sessionId], runList, ", " )
				for ( runIndex = 1 ; runIndex <= runCount ; runIndex++ ) { addMember( objectValues[1], "member:" runList[runIndex], "member", runList[runIndex], "", "" ) ; }
			}
		}
		if ( sessionState[sessionId] == "awaiting-review" && ! ( sessionId in reviewAsked ) ) {
			for ( ownerIndex = 1 ; ownerIndex <= ownerCount ; ownerIndex++ ) { addWaiting( "review:" sessionId, ownerIds[ownerIndex], "review", objectValues[3], sessionFounder[sessionId], sessionId, sessionStarted[sessionId] ) ; }
		}
	}
	printf "],\"status\":["
	for ( sessionIndex = 1 ; sessionIndex <= sessionCount ; sessionIndex++ ) {
		sessionId = sessionIds[sessionIndex]
		objectValues[1] = sessionId ; objectValues[2] = sessionState[sessionId] ; objectValues[3] = sessionFounder[sessionId] ; objectValues[4] = sessionMembers[sessionId]
		objectValues[5] = sessionStarted[sessionId] ; objectValues[6] = sessionChapter[sessionId] ; objectValues[7] = askWaiting[sessionId] + 0
		objectValues[8] = ( ! ( sessionId in sessionPaused ) ? "" : sessionState[sessionId] == "paused" ? "held" : "asked" )
		objectValues[9] = ( ( sessionControl[sessionId] == "gone" || sessionControl[sessionId] == "none" ) && sessionState[sessionId] != "finished" ? "gone" : "" )
		if ( sessionIndex > 1 ) { printf "," ; }
		emitObject( "device state member members started chapter waiting pause control", objectValues )
	}
	printf "],\"groups\":["
	for ( groupIndex = 1 ; groupIndex <= groupCount ; groupIndex++ ) {
		objectValues[1] = groupIds[groupIndex] ; objectValues[2] = groupKinds[groupIndex] ; objectValues[3] = groupNames[groupIndex]
		if ( groupIndex > 1 ) { printf "," ; }
		emitObject( "id kind name", objectValues )
	}
	printf "],\"members\":["
	for ( memberIndex = 1 ; memberIndex <= memberCount ; memberIndex++ ) {
		objectValues[1] = memberGroups[memberIndex] ; objectValues[2] = memberAccounts[memberIndex] ; objectValues[3] = memberKinds[memberIndex]
		objectValues[4] = memberNames[memberIndex] ; objectValues[5] = memberTiers[memberIndex] ; objectValues[6] = memberNotes[memberIndex]
		if ( memberIndex > 1 ) { printf "," ; }
		emitObject( "group account kind name tier note", objectValues )
	}
	for ( askIndex = 1 ; askIndex <= askCount ; askIndex++ ) {
		if ( askAddressees[askIndex] == "human-owner" ) {
			for ( ownerIndex = 1 ; ownerIndex <= ownerCount ; ownerIndex++ ) { addWaiting( askIds[askIndex], ownerIds[ownerIndex], askKinds[askIndex], askTexts[askIndex], askOwners[askIndex], askSessions[askIndex], askSinces[askIndex], askItems[askIndex] ) ; }
		} else if ( askAddressees[askIndex] in contactName ) { addWaiting( askIds[askIndex], askAddressees[askIndex], askKinds[askIndex], askTexts[askIndex], askOwners[askIndex], askSessions[askIndex], askSinces[askIndex] ) ; }
	}
	for ( projectIndex = 1 ; projectIndex <= projectCount ; projectIndex++ ) {
		projectId = projectNames[projectIndex] ; gsub( "/", ":", projectId )
		for ( ownerIndex = 1 ; ownerIndex <= ownerCount ; ownerIndex++ ) { addWaiting( "project:" projectId, ownerIds[ownerIndex], "project", projectNames[projectIndex], projectStates[projectIndex] ) ; }
	}
	printf "],\"inbox\":["
	for ( waitIndex = 1 ; waitIndex <= waitCount ; waitIndex++ ) {
		objectValues[1] = waitIds[waitIndex] ; objectValues[2] = waitAccounts[waitIndex] ; objectValues[3] = waitKinds[waitIndex] ; objectValues[4] = waitNames[waitIndex]
		objectValues[5] = waitNotes[waitIndex] ; objectValues[6] = waitDevices[waitIndex] ; objectValues[7] = waitSinces[waitIndex] ; objectValues[8] = waitItems[waitIndex]
		if ( waitIndex > 1 ) { printf "," ; }
		emitObject( "id account kind name note device since item", objectValues )
	}
	printf "],\"notices\":["
	for ( noticeIndex = 1 ; noticeIndex <= noticeCount ; noticeIndex++ ) {
		objectValues[1] = noticeIds[noticeIndex]
		if ( noticeIndex > 1 ) { printf "," ; }
		emitObject( "id", objectValues )
	}
	printf "],\"addresses\":["
	for ( addressIndex = 1 ; addressIndex <= addressCount ; addressIndex++ ) {
		objectValues[1] = addressTexts[addressIndex]
		if ( addressIndex > 1 ) { printf "," ; }
		emitObject( "address", objectValues )
	}
	print "]}"
}
