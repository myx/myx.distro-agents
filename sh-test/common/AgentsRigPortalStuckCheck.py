#!/usr/bin/env python3
## AgentsRigPortalStuckCheck.py <package> <rig folder> -- the cases of AgentsRigPortalStuckCheck.test.sh, which makes the scratch rig. One line a case, and exit 1 with any failed.

import json
import os
import re
import subprocess
import sys

packageRoot, scratchFolder = sys.argv[1], sys.argv[2]
rigFolder = os.path.join(packageRoot, "sh-lib/rig")
caseCounts = {"PASS": 0, "FAIL": 0}
ENGINE, BASE, MID, TOP, ZTOP = ["task-20261101T%sZ-%s" % (stampText, nameText) for stampText, nameText in (("0800", "engine"), ("0900", "base"), ("1000", "mid"), ("1100", "top"), ("1200", "ztop"))]
LOOPA, LOOPB = "task-20261102T0800Z-loopa", "task-20261102T0900Z-loopb"
WAIT, LONE = "task-20261103T0800Z-wait", "task-20261104T0800Z-lone"
REV, ASKREV, ZHID = "task-20261105T0800Z-rev", "task-20261105T0900Z-askrev", "task-20261106T0800Z-zeta"
DATE_TEXT = r"^\d{4}-\d\d-\d\d \d\d:\d\d [+-]\d{4}$"


def check(caseText, gotValue, wantValue):
    caseWord = "PASS" if gotValue == wantValue else "FAIL"
    caseCounts[caseWord] += 1
    print("  %s  %s" % (caseWord, caseText) + ("" if caseWord == "PASS" else "\n        got:  %r\n        want: %r" % (gotValue, wantValue)), flush=True)


def askId(fileName):
    with open(os.path.join(scratchFolder, fileName), encoding="utf-8") as idStream:
        return idStream.read().split()[-1]


def readStuck(accountName, tierName, roleName=""):
    runResult = subprocess.run(["bash", os.path.join(rigFolder, "AgentsRigPortalTool.sh"), "stuck-read"],
                               input=json.dumps({"person": {"account": accountName, "tier": tierName}, "role": roleName, "arguments": {}}), capture_output=True, text=True)
    if runResult.returncode != 0:
        check("stuck-read answers for %s %s %s" % (accountName, tierName, roleName), (runResult.returncode, runResult.stderr[-600:]), (0, ""))
        return {"counts": {}, "items": [], "more": None}
    frameData = json.loads(runResult.stdout)
    if frameData["command"] != "stuck-items":
        sys.exit("⛔ ERROR: no answer of what is stuck: %r" % frameData)
    return frameData["arguments"]


def mapBuilds(askCall):
    ## the product maps one call builds, as the stand-in awk of the rig notes them
    countPath = os.path.join(scratchFolder, "map.count")
    open(countPath, "w").close()
    askCall()
    with open(countPath, encoding="utf-8") as countStream:
        return len(countStream.readlines())


def rowsById(stuckData):
    return {rowData["id"]: rowData for rowData in stuckData["items"]}


def pick(rowData, *fieldNames):
    return tuple((rowData or {}).get(fieldName) for fieldName in fieldNames)


ASK_ONE, ASK_ADA, ASK_DROP, ASK_ZETA, ASK_REV = [askId(fileName) for fileName in ("ask-one", "ask-ada", "ask-drop", "ask-zeta", "ask-rev")]
ownerData = readStuck("boss", "tier-owner")
ownerRows = rowsById(ownerData)
consoleRun = subprocess.run(["bash", os.path.join(packageRoot, "sh-scripts/DistroAgentsTools.fn.sh"), "--manager-stuck-list"], capture_output=True, text=True)
check("the console has the rows of the owner, in their order", (consoleRun.returncode, [rowLine.split("\t") for rowLine in consoleRun.stdout.splitlines()]),
      (0, [[str(rowData[fieldName]) for fieldName in ("kind", "id", "name", "state", "since", "waits", "holds", "products", "device", "run")] for rowData in ownerData["items"]]))
check("the frame holds counts, items and more, and nothing else", sorted(ownerData), ["counts", "items", "more"])
check("a row holds these fields", sorted(ownerData["items"][0]) if ownerData["items"] else [], ["device", "holds", "id", "kind", "name", "products", "run", "since", "state", "waits"])
check("each cause is one row, and a held item, a second of a circle and an asking session are none", sorted(ownerRows),
      sorted([ASK_ONE, ASK_ADA, ASK_DROP, ASK_ZETA, BASE, LOOPA, WAIT, LONE, REV, ASKREV, ZHID, "s-idle", "s-f2", "s-zfail", "s-dead"]))
check("the numbers of the kinds", (ownerData["counts"], ownerData["more"]), ({"question": 4, "review": 2, "item": 5, "session": 1, "run": 3}, False))
check("a question: its id, text, addressee, session and no state", pick(ownerRows.get(ASK_ONE), "kind", "name", "waits", "device", "state", "holds"), ("question", "May the middle be restarted?", "human-owner", "s-ask", "", 2))
check("and since when it was asked", bool(re.match(DATE_TEXT, str(pick(ownerRows.get(ASK_ONE), "since")[0]))), True)
check("a review since its epoch, a number, waits for its reviewer", pick(ownerRows.get(REV), "kind", "name", "since", "waits", "state", "products"), ("review", "To be reviewed", 1793000000, "magic-tester", "review", "rmm2"))
check("a review with no reviewer waits for whom its question was put to, since it was resolved", pick(ownerRows.get(ASKREV), "kind", "since", "waits"), ("review", "2026-11-06 10:00 +0200", "human-owner"))
check("an item since it was groomed holds the chain behind it", pick(ownerRows.get(BASE), "kind", "name", "since", "holds", "state", "waits", "device"), ("item", "The base", "2026-11-05 10:00 +0200", 3, "backlog", "", ""))
check("a circle shows one row, that holds the other", pick(ownerRows.get(LOOPA), "kind", "holds"), ("item", 1))
check("an item blocked by a running one stands, with its condition and its date", pick(ownerRows.get(WAIT), "kind", "since", "waits", "holds"), ("item", "2026-11-03 08:00 +0200", "waits for the engine", 0))
check("a session that is not closed, since its start, holds the items of the session", pick(ownerRows.get("s-idle"), "kind", "name", "device", "state", "since", "holds", "products"), ("session", "Night build", "s-idle", "unclosed", "2026-11-07 10:00 +0200", 1, "rmm2"))
check("a run that failed, since the first failure of the unbroken row, by the number of the last one", pick(ownerRows.get("s-f2"), "kind", "name", "state", "device", "since", "run"), ("run", "keeper-x", "nightly", "s-f2", "2026-11-09 09:00 +0200", "box-f2"))
check("no other cause names a run", sorted({rowData.get("run") for rowData in ownerData["items"] if rowData["kind"] != "run"}), [""])
check("a run that died is one that failed, whatever word its close left, and one that a person ended is none", (pick(ownerRows.get("s-dead"), "kind", "state"), "s-kill" in ownerRows), (("run", "weekly"), False))
check("the largest weight first, then the oldest", [rowData["id"] if rowData["kind"] != "question" else "question" for rowData in ownerData["items"]],
      [BASE, "question", LOOPA, "s-idle", "question", "question", "question", REV, WAIT, LONE, ASKREV, ZHID, "s-f2", "s-zfail", "s-dead"])
check("an admin of the team sees the same", sorted(rowsById(readStuck("ivy", "tier-admin"))), sorted(ownerRows))

adaData = readStuck("ada", "tier-contact")
adaRows = rowsById(adaData)
check("a client of one product sees the rows of that product alone", (sorted(adaRows), adaData["counts"]),
      (sorted([ASK_ONE, ASK_ADA, ASK_DROP, BASE, LOOPA, WAIT, LONE, REV, ASKREV, "s-idle", "s-f2", "s-dead"]), {"question": 3, "review": 2, "item": 4, "session": 1, "run": 2}))
check("and nothing of another product, neither row nor word, and none of the words of the team",
      [wordText for wordText in ("Zebra", "zebra", "secret-word", "zroutine", "s-zeta", "s-zfail", ZTOP, ZHID, "zeta", "magic-tester", "human-owner", "the engine") if wordText in json.dumps(adaData)], [])
check("nor in a number", pick(adaRows.get(BASE), "holds"), (2,))
check("the own question of the client has its text, the others have none", [pick(adaRows.get(rowId), "name", "waits") for rowId in (ASK_ADA, ASK_ONE, ASK_DROP)], [("Which address do you prefer?", ""), ("", ""), ("", "")])
roleData = readStuck("ivy", "tier-admin", "product:zeta")
check("an admin in the role of a product sees that product alone", (sorted(rowsById(roleData)), [wordText for wordText in ("rmm2", "s-idle", BASE) if wordText in json.dumps(roleData)]), (sorted([ASK_ZETA, ZTOP, ZHID, "s-zfail"]), []))
check("in the role of the team its admin sees all, and a client of one product the own question alone", [sorted(rowsById(readStuck(accountName, tierName, "team"))) for accountName, tierName in (("ivy", "tier-admin"), ("ada", "tier-contact"))], [sorted(ownerRows), [ASK_ADA]])
check("in the role of two products the rows of both are seen, and an item of one held by the other is in the chain behind it", sorted(rowsById(readStuck("ivy", "tier-admin", "product:rmm2 product:zeta"))), sorted(ownerRows))
check("and is told neither the question nor the words of the wait", [pick(rowData, "name", "waits") for rowData in roleData["items"] if rowData["id"] in (ASK_ZETA, ZHID)], [("", ""), ("Zebra own wait", "")])


check("one call builds the product map once: for the owner, a client of one product and an admin in the role of one",
      [mapBuilds(lambda: readStuck(*personWords)) for personWords in (("boss", "tier-owner"), ("ada", "tier-contact"), ("ivy", "tier-admin", "product:zeta"))], [1, 1, 1])


def rigRun(commandWords, inputText, **envValues):
    subprocess.run(commandWords, input=inputText, capture_output=True, text=True, check=True, env=dict(os.environ, **envValues))


toolsProgram = os.path.join(packageRoot, "sh-scripts/DistroAgentsTools.fn.sh")
rigRun(["bash", toolsProgram, "--intern-op-pending-reply-close", ASK_ONE, "--if-open", "--status", "reply-received", "--verdict", "yes"], "")
rigRun(["bash", toolsProgram, "--intern-op-pending-reply-close", ASK_DROP, "--if-open", "--status", "withdrawn", "--withdrawn-by", "keeper-x", "--withdraw-reason", "not needed"], "")
rigRun(["bash", toolsProgram, "--intern-op-board-upsert-move-edit", "processed", LONE + ".md", "--from-state:blocked", "--context", "rig"], "{ print ; }\n", MDAT_SPAWN_AGENT="rig-member")
rigRun(["bash", os.path.join(scratchFolder, "session-write.sh"), "box-good"],
       "---\nsession-id: s-good\nspawn-id: box-good\nworkspace: ws\nowner: keeper-x\nroutine: nightly\nstatus: spawn-succeeded\nstarted-at: 2026-11-11 09:00 +0200\nitem-products: rmm2\n---\n\n# Spawn session: s-good\n")
laterData = readStuck("boss", "tier-owner")
laterRows = rowsById(laterData)
check("an answered and a withdrawn question leave, and their sessions stand for themselves", [rowId in laterRows for rowId in (ASK_ONE, ASK_DROP, "s-ask", "s-wd")], [False, False, True, True])
check("an item moved to processed leaves", LONE in laterRows, False)
check("a later good run of the member and routine takes the run away", ("s-f2" in laterRows, "s-zfail" in laterRows), (False, True))


def fedRows(inputText, seesAll="yes", **envValues):
    awkResult = subprocess.run(["awk", "-v", "seesAll=" + seesAll, "-f", os.path.join(packageRoot, "sh-lib/manager/AgentsManagerDateMinutes.awk"), "-f", os.path.join(rigFolder, "AgentsRigPortalStuckRows.awk")],
                               input=inputText, capture_output=True, text=True, check=True, env=dict(os.environ, **envValues))
    return {fieldList[3]: fieldList for fieldList in (lineText.split("\t") for lineText in awkResult.stdout.splitlines())}


def itemLines(stateWord, itemName, blockedBy="", reviewBy=""):
    return "ITEM: %s\t%s\trmm2\t-\tno\ncard\t%s\tTitle\ttask\tx\t2026-01-01 10:00 +0200\t\t\t%s\t%s\t\t\t\t\n" % (stateWord, itemName, itemName, blockedBy, reviewBy)


def sessionLine(sessionId, sessionName, stateWord, tallyText, stateAt="-"):
    return "\t".join(["session", sessionId, sessionName, stateWord, "2026-01-02_10:00_+0200", "-", "1", tallyText, stateWord, stateAt]) + "\n"


fedData = fedRows("ITEM: review\tr-one\t-\t-\tno\ncard\tr-one\tOne\ttask\tx\t2026-01-01 10:00 +0200\t\t\t\t\ts-park\t\t\t\n"
                  + sessionLine("s-pause", "Held_one", "paused", "paused=1", "2026-01-03_10:00_+0200") + sessionLine("s-park", "-", "awaiting-review", "parked=1")
                  + sessionLine("s-park2", "-", "awaiting-review", "parked=1") + sessionLine("s-duty", "Duty", "waiting", "idling=1") + sessionLine("s-wait", "W", "waiting", "idling=1,waiting=1")
                  + sessionLine("s-run", "R", "running", "thinking=1")
                  + "run\ts-pause\tbox-p\tkeeper-x\tspawn-failed\tgone\tfailed\n"
                  + "history\nrun\tbox-p\ts-pause\tkeeper-x\tnightly\tspawn-failed\t2026-01-04 10:00 +0200\n")
check("a paused session, one that awaits a review nobody names, and one that waits for an answer are rows", sorted(fedData), ["r-one", "s-park2", "s-pause", "s-wait"])
check("a session since its stored state, else its start, named by its name, else its id",
      [(fedData.get(rowId) or [""] * 11)[5:8:2] for rowId in ("s-pause", "s-park2")], [["Held one", "2026-01-03 10:00 +0200"], ["s-park2", "2026-01-02 10:00 +0200"]])

circleData = fedRows(itemLines("blocked", "a-tail", "b-loop") + itemLines("blocked", "b-loop", "c-loop") + itemLines("blocked", "c-loop", "b-loop") + itemLines("blocked", "d-loop", "e-review") + itemLines("review", "e-review", "d-loop"))
check("what hangs on a circle is held by its one row, and a review in a circle is that row", {rowId: rowFields[1] for rowId, rowFields in circleData.items()}, {"b-loop": "2", "e-review": "1"})

reviewAsks = "".join("PENDING-REPLY: ask-%s\nkind: review\nitem: %s.md\naddress-to: %s\nquestion: Please accept it.\n" % (itemName, itemName, accountName) for itemName, accountName in (("r-boss", "boss"), ("r-mine", "ada"), ("r-named", "ada")))
reviewData = fedRows(itemLines("review", "r-boss") + itemLines("review", "r-mine") + itemLines("review", "r-named", "", "magic-tester") + reviewAsks, "", STUCK_HELD="rmm2", STUCK_ACCOUNT="ada")
check("a review asked of the person says so, and names nobody else", {rowId: rowFields[8] for rowId, rowFields in reviewData.items()}, {"r-boss": "", "r-mine": "ada", "r-named": "ada"})

manyRows = "".join("row\t0\t%d\tid-%02d\titem\tTitle\tblocked\t\t\t\t\n" % (rowNumber, rowNumber) for rowNumber in range(51))
cutFrame = json.loads(subprocess.run(["awk", "-v", "shownLimit=50", "-f", os.path.join(rigFolder, "AgentsRigJsonEmit.awk"), "-f", os.path.join(rigFolder, "AgentsRigPortalStuckFrame.awk")], input=manyRows, capture_output=True, text=True, check=True).stdout)["arguments"]
check("rows past the limit are cut, and it says so, with the numbers of all", (len(cutFrame["items"]), cutFrame["items"][-1]["id"], cutFrame["more"], cutFrame["counts"]), (50, "id-49", True, {"item": 51}))

## the store the product map is built from, gone
contactsFolder = os.path.join(os.environ["MDAT_DATA_ROOT"], "contacts")
os.rename(contactsFolder, contactsFolder + ".away")
bareRuns = [subprocess.run(["bash", os.path.join(rigFolder, "AgentsRigPortalTool.sh"), "stuck-read"], input=json.dumps({"person": {"account": accountName, "tier": tierName}, "role": "", "arguments": {}}), capture_output=True, text=True)
            for accountName, tierName in (("boss", "tier-owner"), ("ada", "tier-contact"))]
os.rename(contactsFolder + ".away", contactsFolder)
check("with no store of contacts the owner is still answered, and a client of a product is refused", [runResult.returncode for runResult in bareRuns], [0, 2])

print("%d PASS, %d FAIL" % (caseCounts["PASS"], caseCounts["FAIL"]))
sys.exit(1 if caseCounts["FAIL"] else 0)
