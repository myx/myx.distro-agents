#!/usr/bin/env awk

# Renders --intern-op-check-configs's per-key OK/WARN/FAIL/SKIP lines as a
# compact, plain-language main-loop readiness report. Run under LC_ALL=C for
# byte safety.
#
# WHY THIS FILE EXISTS. Main-loop gates loop entry on a small readiness FLOOR.
# This renders the floor as one aligned, scannable list with a single verdict
# line, glossing each config key into plain words and hiding the noise.
#
# THE FLOOR IS GENERIC, NOT SLACK-SPECIFIC. The required items gate the loop: a
# team data directory, BASIC COMMS -- the loop's own ability to reach the
# human-owner -- and the agent CLI service every iteration spawns through,
# without which each spawn fails rc=5 and the backoff walks to its ceiling in
# silence. Basic comms is satisfied by ANY ONE transport (an OR over transport
# groups, each an AND over the keys that transport needs). Today the only
# transport is Slack (team channel + owner DM); a Telegram or email transport is
# added later by appending a group in BEGIN, never by redefining the floor. The
# activity-log and alert channels are NOT floor items -- their absence never
# gates the loop; the send path falls those over to the team channel instead.
#
# A DIAGNOSED ITEM IS NEITHER. It is a state the loop cannot fix and no config
# key holds -- today, whether the selected agent CLI is signed in, which the
# main-loop arm reads from the CLI itself and hands over as one more verdict
# line. It is named in the report so an unauthenticated machine is told so at
# entry instead of failing every iteration opaquely, and it never gates: the
# probe answers for one CLI only, so a machine it cannot read reports "not
# checked" rather than being refused. It carries no ph[]/keyScope[] entry
# either, since there is nothing for the operator to --upsert.
#
# It builds ON check-configs rather than re-reading config: it consumes only
# the `KEY: STATUS` verdict lines (any other line -- fix hints, warnings, error
# text -- is ignored), owns the floor policy itself, and the verdict it prints
# and the exit status it gates on are one computation. Exit 0 = ready, exit 1 =
# not ready, so a caller gates on this program's own status.

function keyPresent(keyName) { return (statusMap[keyName] == "OK" || statusMap[keyName] == "WARN") ; }
function keyWarn(keyName)    { return (statusMap[keyName] == "WARN") ; }

# Evaluates a floor item's transport groups (groups by "|", keys within a group
# by ","). Satisfied when ANY one group has all its keys present. Results are
# returned through globals floorSatisfied / floorWarned, since awk returns one value.
function evalFloor(itemSpec,   groupCount, groupList, groupIndex, keyCount, keyList, loopIndex, allPresent, anyWarn) {
	floorSatisfied = 0 ; floorWarned = 0
	groupCount = split(itemSpec, groupList, "|")
	for (groupIndex = 1; groupIndex <= groupCount; groupIndex++) {
		keyCount = split(groupList[groupIndex], keyList, ",")
		allPresent = 1 ; anyWarn = 0
		for (loopIndex = 1; loopIndex <= keyCount; loopIndex++) {
			if (!keyPresent(keyList[loopIndex])) allPresent = 0
			if (keyWarn(keyList[loopIndex]))     anyWarn = 1
		}
		if (allPresent) { floorSatisfied = 1 ; if (anyWarn) floorWarned = 1 ; return ; }
	}
}

function addItem(itemLabel, itemType, itemSpec) {
	itemCount++
	itemLabelList[itemCount] = itemLabel ; itemTypeList[itemCount] = itemType ; itemSpecList[itemCount] = itemSpec
	if (length(itemLabel) > maxWidth) maxWidth = length(itemLabel)
}

function leaderDots(cellText, cellWidth,   dotCount, scanPart, loopIndex) {
	dotCount = cellWidth - length(cellText) + 4
	scanPart = ""
	for (loopIndex = 0; loopIndex < dotCount; loopIndex++) scanPart = scanPart "."
	return scanPart
}

function padRight(cellText, cellWidth,   paddedText) {
	paddedText = cellText
	while (length(paddedText) < cellWidth) paddedText = paddedText " "
	return paddedText
}

BEGIN {
	itemCount = 0 ; maxWidth = 0
	# Display order. A "floor" item gates the loop; "optional" and "diagnosed"
	# items never do. A floor item's spec is transport groups (OR of AND); an
	# optional or diagnosed item's spec is its single backing key. Add a
	# transport to Basic comms by appending "|<key>,<key>" to its spec -- the
	# floor itself does not change.
	addItem("Team data directory",  "floor",      "TEAM_DATA_DIRECTORY")
	addItem("Basic comms",          "floor",      "SLACK_CHANNEL_MAGIC_TEAM,SLACK_CHANNEL_HUMAN_OWNER")
	addItem("Agent CLI service",    "floor",      "SPAWN_TIER_NORMAL")
	addItem("Agent CLI sign-in",    "diagnosed",  "SPAWN_CLI_AUTHENTICATED")
	addItem("Activity-log channel", "optional",   "SLACK_CHANNEL_EVENT_TRACK")
	addItem("Alert channel",        "optional",   "SLACK_CHANNEL_EVENT_ALERT")

	# The `--owner-setup-<domain>` that owns fixing each floor key -- a fix hint
	# never prints a raw --agents-config-option --upsert command, it points here
	# instead, so the reader gets that domain's own Block1/Block2 report.
	# SPAWN_TIER_NORMAL is the preset the spawn runs on, and it is owned by the CLI domains, so both are named.
	keyDomain["TEAM_DATA_DIRECTORY"]       = "storage"
	keyDomain["SLACK_CHANNEL_MAGIC_TEAM"]  = "slack"
	keyDomain["SLACK_CHANNEL_HUMAN_OWNER"] = "slack"
	keyDomain["SPAWN_TIER_NORMAL"]         = "claude|copilot"
}

/^[A-Z_]+:[ \t]+(OK|WARN|FAIL|SKIP)$/ {
	statusKey = $1
	sub(/:$/, "", statusKey)
	statusMap[statusKey] = $2
}

END {
	print ""
	print "Main-loop readiness"
	print ""
	failCount = 0
	optionalUnset = 0
	signedOut = 0
	floorList = ""
	for (itemIndex = 1; itemIndex <= itemCount; itemIndex++) {
		if (itemTypeList[itemIndex] == "floor") {
			floorList = floorList (floorList == "" ? "" : ", ") itemLabelList[itemIndex]
			evalFloor(itemSpecList[itemIndex])
			if (floorSatisfied) statusWord = floorWarned ? "ready (check)" : "ready"
			else { statusWord = "MISSING" ; failCount++ ; }
		} else if (itemTypeList[itemIndex] == "diagnosed") {
			if (statusMap[itemSpecList[itemIndex]] == "OK") statusWord = "signed in"
			else if (statusMap[itemSpecList[itemIndex]] == "FAIL") { statusWord = "NOT SIGNED IN" ; signedOut++ ; }
			else statusWord = "not checked"
		} else {
			if (keyPresent(itemSpecList[itemIndex])) statusWord = keyWarn(itemSpecList[itemIndex]) ? "ready (check)" : "ready"
			else { statusWord = "not set" ; optionalUnset++ ; }
		}
		printf "  %s %s %s\n", itemLabelList[itemIndex], leaderDots(itemLabelList[itemIndex], maxWidth), statusWord
	}
	if (optionalUnset > 0) {
		print ""
		print "  (optional channels left unset fall over to the team channel)"
	}
	# Named, never gated: claude is the one CLI whose sign-in state is readable,
	# so a FAIL can only have come from it and this is the command that fixes it.
	if (signedOut > 0) {
		print ""
		print "  (the selected agent CLI is installed and selected but signed out, so"
		print "   every spawn will fail -- sign in yourself with: claude auth login)"
	}
	print ""
	if (failCount == 0) {
		printf "READY: required floor present (%s) -- starting the loop.\n", floorList
		exit 0
	}
	printf "NOT READY: required floor incomplete -- loop not started.\n"
	print ""
	print "Set each missing floor item, then start the loop again:"
	for (itemIndex = 1; itemIndex <= itemCount; itemIndex++) {
		if (itemTypeList[itemIndex] != "floor") continue
		evalFloor(itemSpecList[itemIndex])
		if (floorSatisfied) continue
		groupTotal = split(itemSpecList[itemIndex], floorGroups, "|")
		keyTotal = split(floorGroups[1], keyParts, ",")
		domainCount = 0
		for (loopIndex = 1; loopIndex <= keyTotal; loopIndex++) {
			if (keyPresent(keyParts[loopIndex])) continue
			domainText = keyDomain[keyParts[loopIndex]]
			alreadyNamed = 0
			for (seenIndex = 1; seenIndex <= domainCount; seenIndex++) if (seenDomain[seenIndex] == domainText) alreadyNamed = 1
			if (alreadyNamed) continue
			domainCount++ ; seenDomain[domainCount] = domainText
			altCount = split(domainText, domainParts, "|")
			setupCommand = "DistroAgentsTools.fn.sh --owner-setup-" domainParts[1]
			for (scanPart = 2; scanPart <= altCount; scanPart++) setupCommand = setupCommand " (or --owner-setup-" domainParts[scanPart] ")"
			printf "  %s  %s\n", padRight(itemLabelList[itemIndex], maxWidth), setupCommand
		}
	}
	exit 1
}
