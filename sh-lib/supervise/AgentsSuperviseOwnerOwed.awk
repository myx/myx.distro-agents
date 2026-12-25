#!/usr/bin/env awk
## Which messages of the human-owner no other account answered (S13 `owner-owed`). Reads the comms cache's
## `YYYYMM/messages.txt` files named on the command line, one line a message, `<ts> | <author> | <text>`, and prints
## `owner-owed <ws> <conversation>:<ts> age=<n>m <first words>` for each of the owner's messages that no message of
## another account follows in its own thread. Its own thread is the conversation it was read in; for a message a thread
## folder carries, it is that thread.
## -v ws the workspace's name, owner the owner's account id, team the team channel's id, now the scan's clock,
## headBytes the head's length. A conversation is read when it is the team channel or a direct one, and nothing else:
## another channel, and a mentions or search partition, hold no conversation of his.
## THE FOLDER'S CONVERSATION AND THREAD COME FROM ITS OWN `.state.txt` PULLING LINE, `slack-conversation <target>` or
## `slack-thread <channel>:<thread ts>`, as the cache-to-inbox transfer reads them, or from the line of a thread folder our own
## post made, `slack-local-thread <channel>:<thread ts>`, which nothing pulls (AgentsToolsCommsCachePostStore): the store owns that fact, and a
## folder's name is no second owner of it. LC_ALL=C.
## A DIRECT CONVERSATION IS ONE EXCHANGE: the cache keeps each post of it as a thread folder of its own, so his message in the thread of our
## earlier post is answered by our next post, which stands in another folder. There a message of another account in the same conversation
## answers it when it follows within exchangeSeconds (default 3600): a later post on another matter answers nothing of his, and a late answer
## clears the line only by standing in his own thread. The team channel keeps the thread rule, since a later post of anyone there answers nothing of his.

function tsAfter(tsOne, tsTwo,   oneSec, twoSec, oneFrac, twoFrac) {
	if (tsTwo == "") return 1
	oneSec = tsOne ; sub(/\..*/, "", oneSec) ; twoSec = tsTwo ; sub(/\..*/, "", twoSec)
	if (oneSec + 0 != twoSec + 0) return (oneSec + 0 > twoSec + 0)
	oneFrac = "000000" ; if (index(tsOne, ".")) { oneFrac = substr(tsOne, index(tsOne, ".") + 1) ; oneFrac = substr(oneFrac "000000", 1, 6) ; }
	twoFrac = "000000" ; if (index(tsTwo, ".")) { twoFrac = substr(tsTwo, index(tsTwo, ".") + 1) ; twoFrac = substr(twoFrac "000000", 1, 6) ; }
	return (oneFrac + 0 > twoFrac + 0)
}

## A folder's own pulling line read into owedConv and owedThread: the conversation it is, and the thread where it is one.
function readPulling(   pullLine, pullWord, pullCount, pullFields, pullTarget) {
	owedConv = "" ; owedThread = ""
	while ((getline pullLine < (owedDir "/.state.txt")) > 0) {
		pullCount = split(pullLine, pullFields, " ")
		if (pullCount < 2 || (pullFields[1] != "slack-conversation" && pullFields[1] != "slack-thread" && pullFields[1] != "slack-local-thread")) continue
		pullTarget = pullFields[2]
		if (pullFields[1] != "slack-conversation" && index(pullTarget, ":")) {
			owedThread = substr(pullTarget, index(pullTarget, ":") + 1)
			pullTarget = substr(pullTarget, 1, index(pullTarget, ":") - 1)
		}
		break
	}
	close(owedDir "/.state.txt")
	if (pullTarget ~ /^[CD][A-Z0-9]+$/ && (pullTarget == owedTeamChannel || pullTarget ~ /^D/)) owedConv = pullTarget
}

BEGIN { if (exchangeSeconds == "") exchangeSeconds = 3600 ; }

FNR == 1 {
	owedDir = FILENAME
	sub(/\/[0-9][0-9][0-9][0-9][0-9][0-9]\/messages\.txt$/, "", owedDir)
	readPulling()
}

owedConv == "" { next ; }

{
	owedAt = index($0, " | ") ; if (owedAt == 0) next
	owedTs = substr($0, 1, owedAt - 1)
	if (owedTs !~ /^[0-9]+\.[0-9]+$/) next
	owedRest = substr($0, owedAt + 3)
	owedAt = index(owedRest, " | ") ; if (owedAt == 0) next
	owedWho = substr(owedRest, 1, owedAt - 1)
	owedText = substr(owedRest, owedAt + 3)
	if (owedWho == "") next
	owedKey = owedConv "\037" owedThread
	if (owedWho != owedOwnerAccount) {
		if (tsAfter(owedTs, owedOther[owedKey])) owedOther[owedKey] = owedTs
		if (owedConv ~ /^D/) owedDmAt[owedConv, ++owedDmCount[owedConv]] = owedTs + 0
		next
	}
	owedOwn = owedConv "\037" owedTs
	if (!(owedOwn in owedSeen)) {
		owedSeen[owedOwn] = ++owedCount
		owedList[owedCount] = owedOwn
		owedConvOf[owedOwn] = owedConv
		owedWhen[owedOwn] = owedTs
		owedBody[owedOwn] = owedText
		owedIn[owedOwn] = owedThread
	} else if (owedIn[owedOwn] == "" && owedThread != "") owedIn[owedOwn] = owedThread
}

END {
	for (owedIndex = 1 ; owedIndex <= owedCount ; owedIndex++) {
		owedOwn = owedList[owedIndex]
		owedAt = owedWhen[owedOwn]
		if (tsAfter(owedOther[owedConvOf[owedOwn] "\037" owedIn[owedOwn]], owedAt)) continue
		if (owedIn[owedOwn] == "" && tsAfter(owedOther[owedConvOf[owedOwn] "\037" owedAt], owedAt)) continue
		if (owedConvOf[owedOwn] ~ /^D/) {
			owedAnswered = 0
			for (owedAt2 = 1 ; owedAt2 <= owedDmCount[owedConvOf[owedOwn]] ; owedAt2++) {
				owedGap = owedDmAt[owedConvOf[owedOwn], owedAt2] - (owedAt + 0)
				if (owedGap > 0 && owedGap <= exchangeSeconds) { owedAnswered = 1 ; break ; }
			}
			if (owedAnswered) continue
		}
		owedAge = int((owedClock - substr(owedAt, 1, index(owedAt, ".") - 1)) / 60)
		if (owedAge < 0) owedAge = 0
		owedHead = owedBody[owedOwn]
		while (match(owedHead, /^\[[^]]*\] /)) owedHead = substr(owedHead, RLENGTH + 1)
		gsub(/[\036\037]/, " ", owedHead)
		gsub(/[[:space:]]+/, " ", owedHead)
		sub(/^ /, "", owedHead)
		printf "owner-owed %s %s:%s age=%dm %s\n", owedWorkspace, owedConvOf[owedOwn], owedAt, owedAge, substr(owedHead, 1, headBytes)
	}
}
