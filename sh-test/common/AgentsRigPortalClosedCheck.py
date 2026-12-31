#!/usr/bin/env python3
## AgentsRigPortalClosedCheck.py <package> <rig folder> -- the cases of AgentsRigPortalClosedCheck.test.sh, which makes the scratch rig. One line a case, and exit 1 with any failed.
## The sessions of the rig are written and closed here, through the session store and the writer of the closed index.

import json
import os
import re
import subprocess
import sys

packageRoot, scratchFolder = sys.argv[1], sys.argv[2]
rigFolder = os.path.join(packageRoot, "sh-lib/rig")
agentsRoot = os.path.join(os.environ["MMDAPP"], ".local/agents")
caseCounts = {"PASS": 0, "FAIL": 0}
startedText = "2026-11-20 10:00 +0200"


def check(caseText, gotValue, wantValue):
    caseWord = "PASS" if gotValue == wantValue else "FAIL"
    caseCounts[caseWord] += 1
    print("  %s  %s" % (caseWord, caseText) + ("" if caseWord == "PASS" else "\n        got:  %r\n        want: %r" % (gotValue, wantValue)), flush=True)


def closeSessions(sessionList):
    ## a session with no product here has its record already, and is only closed again
    blockList = []
    for sessionId, productName, routineName, endWord in sessionList:
        blockList.append(sessionId + "\t" + endWord)
        if productName:
            headLines = ["session-id: " + sessionId, "spawn-id: " + sessionId, "host: rig", "workspace: ws", "owner: keeper-x", "status: spawn-succeeded", "started-at: " + startedText, "item-products: " + productName]
            headLines += ["routine: " + routineName] if routineName else []
            blockList += ["---"] + headLines + ["---", "", "# Spawn session: " + sessionId]
        blockList.append(".")
    writeResult = subprocess.run(["bash", os.path.join(scratchFolder, "session-close.sh")], input="\n".join(blockList) + "\n", capture_output=True, text=True)
    if writeResult.returncode != 0:
        sys.exit("⛔ ERROR: the sessions could not be closed -- refusing to report a result: " + writeResult.stderr[-600:])


def askTool(commandName, accountName, tierName, roleName, askArguments):
    return subprocess.run(["bash", os.path.join(rigFolder, "AgentsRigPortalTool.sh"), commandName],
                          input=json.dumps({"person": {"account": accountName, "tier": tierName}, "role": roleName, "arguments": askArguments}), capture_output=True, text=True)


def askClosed(accountName, tierName, roleName="", **askArguments):
    return askTool("closed-read", accountName, tierName, roleName, askArguments)


def openSession(personWords, sessionId, roleName=""):
    ## what is opened, or the reason it is not
    runResult = askTool("session-open", *personWords, roleName, {"id": sessionId})
    return json.loads(runResult.stdout) if runResult.returncode == 0 else (runResult.returncode, (runResult.stderr.strip().splitlines() or [""])[-1])


def cardsOf(openedFrame):
    return [cardName for cardName in ("steps", "said") if cardName in openedFrame["arguments"]] if isinstance(openedFrame, dict) else openedFrame


def readClosed(accountName, tierName, roleName="", **askArguments):
    runResult = askClosed(accountName, tierName, roleName, **askArguments)
    frameData = json.loads(runResult.stdout) if runResult.returncode == 0 else {}
    if frameData.get("command") != "closed-sessions":
        check("closed-read answers %s %s %s %r" % (accountName, tierName, roleName, askArguments), (runResult.returncode, runResult.stderr[-600:]), (0, ""))
        return {"items": [], "more": None, "page": None}
    return frameData["arguments"]


def mapBuilds(askCall):
    ## the product maps one call builds, as the stand-in awk of the rig notes them
    countPath = os.path.join(scratchFolder, "map.count")
    open(countPath, "w").close()
    askCall()
    with open(countPath, encoding="utf-8") as countStream:
        return len(countStream.readlines())


def idsOf(closedData):
    return [itemData["id"] for itemData in closedData["items"]]


def pageOf(closedData):
    return (idsOf(closedData), closedData["more"], closedData["page"])


def numbered(sessionNumbers):
    return ["s-%02d" % sessionNumber for sessionNumber in sessionNumbers]


BOSS = ("boss", "tier-owner")
ADA = ("ada", "tier-contact")
check("with no session closed the first page is empty", pageOf(readClosed(*BOSS)), ([], False, 0))
check("and so it is for a person of a product", pageOf(readClosed(*ADA)), ([], False, 0))

closeSessions([("s-%02d" % number, "rmm2" if number % 2 == 0 else "zeta", "nightly", "finished") for number in range(40)])
check("40 closed fill one page, and no more is told", pageOf(readClosed(*BOSS)), (numbered(range(39, -1, -1)), False, 0))
closeSessions([("s-40", "rmm2", "", "finished")])
firstPage = readClosed(*BOSS)
check("of 41 the first page holds 40, newest first, and says there is more", pageOf(firstPage), (numbered(range(40, 0, -1)), True, 0))
check("an item holds these fields", sorted(firstPage["items"][1]) if firstPage["items"] else [], ["closed", "id", "member", "routine", "started", "word"])
itemData = dict(firstPage["items"][1]) if firstPage["items"] else {}
closedText = itemData.pop("closed", "")
check("with the values of the index", itemData, {"id": "s-39", "member": "keeper-x", "routine": "nightly", "started": startedText, "word": "finished"})
check("and the moment of the close as runs-read gives a moment", bool(re.match(r"^\d{4}-\d\d-\d\d \d\d:\d\d [+-]\d{4}$", closedText)), True)
check("a routine the session had none of is empty", firstPage["items"][0]["routine"] if firstPage["items"] else None, "")
for pageValue in (1, "1"):
    check("the second page holds the one left: %r" % pageValue, pageOf(readClosed(*BOSS, page=pageValue)), (["s-00"], False, 1))
check("an empty page is the first", pageOf(readClosed(*BOSS, page=""))[2], 0)
check("a page written with zeros is that page", pageOf(readClosed(*BOSS, page="01")), (["s-00"], False, 1))
check("a page too far is empty", pageOf(readClosed(*BOSS, page=7)), ([], False, 7))
check("so is one far beyond any count", pageOf(readClosed(*BOSS, page="99999999999999999999"))[:2], ([], False))
for wrongPage in ("-1", "1.5", "two", "1 ", "$(id)"):
    runResult = askClosed(*BOSS, page=wrongPage)
    check("a wrong page is refused: %r" % wrongPage, (runResult.returncode, runResult.stdout, runResult.stderr.strip()), (1, "", "no such page"))

check("a person of one product sees its sessions alone, a page short of 40", pageOf(readClosed(*ADA)), (numbered(range(40, 0, -2)), True, 0))
check("and the rest of them on the next page", pageOf(readClosed(*ADA, page=1)), (["s-00"], False, 1))
for personWords in (BOSS, ("ivy", "tier-admin")):
    check("in the role of a product %s sees that product alone" % personWords[0], pageOf(readClosed(*personWords, "product:zeta")), (numbered(range(39, 0, -2)), True, 0))
check("an admin of the team sees all", pageOf(readClosed("ivy", "tier-admin")), (numbered(range(40, 0, -1)), True, 0))
check("in the role of the team its owner and its admin see all, and a person of one product none of it", [pageOf(readClosed(*personWords, "team")) for personWords in (BOSS, ("ivy", "tier-admin"), ADA)], [(numbered(range(40, 0, -1)), True, 0)] * 2 + [([], True, 0)])
check("in the role of two products both are seen", pageOf(readClosed("ivy", "tier-admin", "product:rmm2 product:zeta")), (numbered(range(40, 0, -1)), True, 0))
check("a person whose product closed nothing is told nothing, and may page on", pageOf(readClosed("pam", "tier-contact")), ([], True, 0))
wordsTold = json.dumps([readClosed(*ADA), readClosed(*ADA, page=1)])
check("a client is told no session of another product", [sessionId for sessionId in numbered(range(1, 40, 2)) if sessionId in wordsTold], [])

check("one call builds the product map once for a person of one product or in its role, and never for the owner",
      [mapBuilds(lambda: readClosed(*personWords)) for personWords in (BOSS, ADA, ("ivy", "tier-admin", "product:zeta"))], [0, 1, 1])

closeSessions([("s-05", "", "", "finished")])
check("a session closed again is listed once, at its last close", pageOf(readClosed(*BOSS)), (["s-05"] + numbered(number for number in range(40, 1, -1) if number != 5), True, 0))
check("and not where it stood before", pageOf(readClosed(*BOSS, page=1)), (numbered((1, 0)), False, 1))

wordText = 'закрыта "сразу" \\ $(id)'
closeSessions([("s-words", "rmm2", 'Ночной "обход"', wordText)])
wordsItem = (readClosed(*ADA)["items"] or [{}])[0]
check("words with quotes and Russian letters come through whole", (wordsItem.get("id"), wordsItem.get("routine"), wordsItem.get("word")), ("s-words", 'Ночной "обход"', wordText))

NO_SESSION = (1, "no such session")
openedFrame = openSession(BOSS, "s-39")
openedData = openedFrame["arguments"] if isinstance(openedFrame, dict) else {}
check("a closed session opens as a listed one does", (openedFrame["command"], openedData["device"], openedData["members"], openedData["started"]) if openedData else openedFrame, ("management-start", "s-39", "keeper-x", startedText))
check("the owner is shown its checklist and its transcript, an admin the checklist, and others neither", [cardsOf(openSession(personWords, "s-40")) for personWords in (BOSS, ("ivy", "tier-admin"), ADA)], [["steps", "said"], ["steps"], []])
check("a session of another product is none to a person of one", openSession(ADA, "s-39"), NO_SESSION)
check("in the role of a product nobody opens one of another", [cardsOf(openSession(("ivy", "tier-admin"), sessionId, "product:zeta")) for sessionId in ("s-39", "s-40")], [["steps"], NO_SESSION])
check("a lower tier held for its product counts", [cardsOf(openSession(("lou", "tier-owner"), sessionId)) for sessionId in ("s-39", "s-40")], [["steps", "said"], []])
check("in the role of the team it counts too, and a product held at another tier opens nothing", [openedWords if openedWords == NO_SESSION else cardsOf(openedWords) for openedWords in (openSession(("lou", "tier-owner"), "s-39", "team"), openSession(("lou", "tier-owner"), "s-40", "team"), openSession(ADA, "s-40", "team"))], [["steps", "said"], [], NO_SESSION])
check("in the role of two products the sessions of both open", [cardsOf(openSession(("ivy", "tier-admin"), sessionId, "product:rmm2 product:zeta")) for sessionId in ("s-39", "s-40")], [["steps"]] * 2)
check("a name that is no session", [openSession(BOSS, sessionId) for sessionId in ("", "../ws", "s 1", "-")], [NO_SESSION] * 4)
check("one the rig keeps nothing of is told to who sees all, and is none to others", [openSession(personWords, "s-none") for personWords in (BOSS, ADA)], [(1, "nothing is kept of this session any more"), NO_SESSION])

pageBefore = readClosed(*BOSS)
for folderName in ("spawned", "sessions"):
    os.rename(os.path.join(agentsRoot, folderName), os.path.join(scratchFolder, folderName + ".away"))
check("the page is read from the index alone, with no folder of a session", readClosed(*BOSS), pageBefore)

print("AgentsRigPortalClosedCheck: %d passed, %d failed" % (caseCounts["PASS"], caseCounts["FAIL"]))
sys.exit(1 if caseCounts["FAIL"] else 0)
