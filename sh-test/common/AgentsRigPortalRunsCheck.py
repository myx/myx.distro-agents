#!/usr/bin/env python3
## AgentsRigPortalRunsCheck.py <package> <rig folder> -- the cases of AgentsRigPortalRunsCheck.test.sh, which makes the scratch rig. One line a case, and exit 1 with any failed.
## The runs of the rig are written here, through the session store, with dates counted back from the clock.

import datetime
import json
import os
import socket
import subprocess
import sys

packageRoot, scratchFolder = sys.argv[1], sys.argv[2]
rigFolder = os.path.join(packageRoot, "sh-lib/rig")
caseCounts = {"PASS": 0, "FAIL": 0}
nowTime = datetime.datetime.now().astimezone()
hostName = socket.gethostname().split(".")[0] or "unknown"
runRecords = []


def check(caseText, gotValue, wantValue):
    caseWord = "PASS" if gotValue == wantValue else "FAIL"
    caseCounts[caseWord] += 1
    print("  %s  %s" % (caseWord, caseText) + ("" if caseWord == "PASS" else "\n        got:  %r\n        want: %r" % (gotValue, wantValue)), flush=True)


def dateText(hoursAgo):
    return (nowTime - datetime.timedelta(hours=hoursAgo)).strftime("%Y-%m-%d %H:%M %z")


def addRun(runName, sessionId, statusWord, hoursAgo, productName, routineName="", endedAgo=None, moreLines=()):
    headLines = ["session-id: " + sessionId] if sessionId else []
    headLines += ["spawn-id: " + runName, "host: " + hostName, "workspace: ws", "owner: keeper-x", "status: " + statusWord, "started-at: " + dateText(hoursAgo), "item-products: " + productName]
    headLines += ["routine: " + routineName] if routineName else []
    headLines += ["resolved-at: " + dateText(endedAgo)] if endedAgo is not None else []
    runRecords.append("\n".join([runName, "---"] + headLines + list(moreLines) + ["---", "", "# Spawn session: " + (sessionId or runName), "."]))


addRun("box-fail", "s-fail", "spawn-failed", 1, "rmm2", "nightly", 0.5)
addRun("box-start", "s-start", "spawn-starting", 2, "rmm2")
## the check itself is the process of the live run, which was taken up again and still has the end of its first time
addRun("box-live", "s-live", "spawn-started", 3, "rmm2", endedAgo=2.5, moreLines=["run-process: %d pid:%d" % (os.getpid(), os.getpid())])
addRun("box-done", "s-done", "spawn-succeeded", 4, "rmm2")
addRun("box-open", "s-open", "spawn-started", 5, "rmm2")
addRun("box-dead", "s-dead", "spawn-ended-without-close", 6, "rmm2", "weekly")
addRun("box-kill", "s-kill", "spawn-failed", 7, "rmm2", moreLines=["killed-by: boss"])
addRun("box-old", "s-old", "spawn-failed", 8 * 24, "rmm2")
addRun("box-zeta", "s-zeta", "spawn-failed", 8, "zeta", "zroutine")
addRun("box-none", "", "spawn-failed", 9, "rmm2")
addRun("box-none-old", "", "spawn-failed", 8 * 24 + 1, "rmm2")
for runNumber in range(21):
    addRun("box-page-%02d" % runNumber, "s-page-%02d" % runNumber, "spawn-failed", 10 + runNumber, "page")
addRun("box-page-old", "s-page-old", "spawn-failed", 8 * 24 + 2, "page")
for runNumber in range(51):
    addRun("box-many-%02d" % runNumber, "s-many-%02d" % runNumber, "spawn-succeeded", 40 + runNumber, "many")

writeResult = subprocess.run(["bash", os.path.join(scratchFolder, "session-write.sh")], input="\n".join(runRecords) + "\n", capture_output=True, text=True)
if writeResult.returncode != 0:
    sys.exit("⛔ ERROR: the runs could not be written -- refusing to report a result: " + writeResult.stderr[-600:])
deathFolder = os.path.join(os.environ["MMDAPP"], ".local/agents/sessions/s-dead/control")
os.makedirs(deathFolder, exist_ok=True)
with open(os.path.join(deathFolder, "dead"), "w", encoding="utf-8") as deathStream:
    deathStream.write("box-dead member=keeper-x role=executor found=2026-11-10T10:00:00Z how=told\n")


def askRuns(accountName, tierName, roleName="", **askArguments):
    return subprocess.run(["bash", os.path.join(rigFolder, "AgentsRigPortalTool.sh"), "runs-read"],
                          input=json.dumps({"person": {"account": accountName, "tier": tierName}, "role": roleName, "arguments": askArguments}), capture_output=True, text=True)


def readRuns(accountName, tierName, roleName="", **askArguments):
    runResult = askRuns(accountName, tierName, roleName, **askArguments)
    frameData = json.loads(runResult.stdout) if runResult.returncode == 0 else {}
    if frameData.get("command") != "runs":
        check("runs-read answers %s %s %s %r" % (accountName, tierName, roleName, askArguments), (runResult.returncode, runResult.stderr[-600:]), (0, ""))
        return {"items": [], "more": None}
    return frameData["arguments"]


def mapBuilds(askCall):
    ## the product maps one call builds, as the stand-in awk of the rig notes them
    countPath = os.path.join(scratchFolder, "map.count")
    open(countPath, "w").close()
    askCall()
    with open(countPath, encoding="utf-8") as countStream:
        return len(countStream.readlines())


def runsOf(runsData):
    return [itemData["run"] for itemData in runsData["items"]]


ADA = ("ada", "tier-contact")
for stateName, wantRuns in (("failed", ["box-fail", "box-dead", "box-old"]), ("starting", ["box-start"]), ("going", ["box-live"]), ("done", ["box-done", "box-kill"]), ("open", ["box-open"])):
    check("by the state %s, newest first" % stateName, runsOf(readRuns(*ADA, state=stateName)), wantRuns)

failData = readRuns(*ADA)
check("with no state the failed ones of 7 days, a dead one among them", (runsOf(failData), failData["more"]), (["box-fail", "box-dead"], False))
check("the frame of a client holds items and more, and no unnamed", sorted(failData), ["items", "more"])
check("an item holds these fields", failData["items"][0] if failData["items"] else {},
      {"run": "box-fail", "id": "s-fail", "member": "keeper-x", "routine": "nightly", "state": "failed", "started": dateText(1), "ended": dateText(0.5)})
for stateName, runName in (("starting", "box-start"), ("going", "box-live"), ("done", "box-done"), ("open", "box-open")):
    itemsData = readRuns(*ADA, state=stateName)["items"]
    check("every field of an item %s, empty where the history has none" % stateName, itemsData[0] if itemsData else {},
          {"run": runName, "id": "s-" + runName[4:], "member": "keeper-x", "routine": "", "state": stateName, "started": dateText({"starting": 2, "going": 3, "done": 4, "open": 5}[stateName]), "ended": ""})

firstPage = readRuns("pam", "tier-contact")
check("a page holds 20 of 21 failed, and says there is more", (runsOf(firstPage), firstPage["more"]), (["box-page-%02d" % runNumber for runNumber in range(20)], True))
lastPage = readRuns("pam", "tier-contact", after="box-page-19")
check("the last comes after the run named", (runsOf(lastPage), lastPage["more"]), (["box-page-20"], False))
check("one of 8 days ago is there only by the state", runsOf(readRuns("pam", "tier-contact", state="failed", after="box-page-19")), ["box-page-20", "box-page-old"])
manyPage = readRuns("don", "tier-contact", state="done")
check("a named state has 50 a page", (runsOf(manyPage), manyPage["more"]), (["box-many-%02d" % runNumber for runNumber in range(50)], True))
manyLast = readRuns("don", "tier-contact", state="done", after="box-many-49")
check("and the last after them", (runsOf(manyLast), manyLast["more"]), (["box-many-50"], False))

adminData = readRuns("ivy", "tier-admin")
check("an admin sees every product, and no failed run that names no session", (runsOf(adminData)[:3], [runName for runName in runsOf(adminData) if "none" in runName], adminData["more"]), (["box-fail", "box-dead", "box-zeta"], [], True))
check("and is told how many of those of 7 days name none", adminData.get("unnamed"), 1)
check("in the role of the team its admin sees the same, and a person of one product none of it", (readRuns("ivy", "tier-admin", "team"), runsOf(readRuns(*ADA, "team"))), (adminData, []))
bothData = readRuns("ivy", "tier-admin", "product:rmm2 product:zeta")
check("in the role of two products both are seen, and no number of the rest", (runsOf(bothData), sorted(bothData)), (["box-fail", "box-dead", "box-zeta"], ["items", "more"]))
check("an owner is told so too", readRuns("boss", "tier-owner", state="done").get("unnamed"), 1)

wordsTold = json.dumps([failData] + [readRuns(*ADA, state=stateName) for stateName in ("", "failed", "done", "open")])
check("a client is told no word of another product", [wordText for wordText in ("zeta", "zroutine", "page", "many", "none", "unnamed") if wordText in wordsTold], [])
for personWords in (("boss", "tier-owner"), ("ivy", "tier-admin")):
    roleData = readRuns(*personWords, "product:zeta")
    check("in the role of a product %s sees that product alone, and no number of the rest" % personWords[0], (runsOf(roleData), sorted(roleData)), (["box-zeta"], ["items", "more"]))


check("one call builds the product map once for a person of one product or in its role, and never for the owner",
      [mapBuilds(lambda: readRuns(*personWords)) for personWords in (("boss", "tier-owner"), ADA, ("ivy", "tier-admin", "product:zeta"))], [0, 1, 1])

historyOnly = "\n".join([
    "history",
    "\t".join(["run", "child-one", "parent-one", "magic-architect", "-", "spawn-succeeded", "2026-10-21 19:18 +0000", ""]),
    "\t".join(["run", "parent-one", "parent-one", "magic-architect", "-", "spawn-succeeded", "2026-10-21 19:17 +0000", ""]),
]) + "\n"
historyAnswer = subprocess.run(["awk", "-v", "seesAll=yes", "-f", os.path.join(rigFolder, "AgentsRigPortalRunsRows.awk")],
                               input=historyOnly, capture_output=True, text=True)
check("a history child does not make its absent parent a going run", (historyAnswer.returncode, historyAnswer.stdout), (0, ""))


def refused(runResult):
    return (runResult.returncode, runResult.stdout, runResult.stderr.strip())


check("a wrong state is refused", refused(askRuns(*ADA, state="broken")), (1, "", "no such state of a run"))
check("a wrong after is refused", refused(askRuns(*ADA, after="box-gone")), (1, "", "no such run"))
check("an after of another product is refused the same way", refused(askRuns(*ADA, after="box-zeta")), (1, "", "no such run"))
check("so is a failed run that names no session", refused(askRuns("ivy", "tier-admin", after="box-none")), (1, "", "no such run"))

print("%d PASS, %d FAIL" % (caseCounts["PASS"], caseCounts["FAIL"]))
sys.exit(1 if caseCounts["FAIL"] else 0)
