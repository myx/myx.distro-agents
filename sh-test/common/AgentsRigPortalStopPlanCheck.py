#!/usr/bin/env python3
## AgentsRigPortalStopPlanCheck.py <package> <scratch folder> -- the cases of AgentsRigPortalStopPlanCheck.test.sh, which makes the scratch rig. One line a case, and exit 1 with any failed.

import glob
import json
import os
import subprocess
import sys

packageRoot, rigTmp = sys.argv[1:3]
agentsRoot = os.path.join(rigTmp, "ws/.local/agents")
caseCounts = {"PASS": 0, "FAIL": 0}


def check(caseText, gotValue, wantValue):
    caseWord = "PASS" if gotValue == wantValue else "FAIL"
    caseCounts[caseWord] += 1
    print("  %s  %s" % (caseWord, caseText) + ("" if caseWord == "PASS" else "\n        got:  %r\n        want: %r" % (gotValue, wantValue)), flush=True)


def askTool(commandName, **askArguments):
    return subprocess.run(["bash", os.path.join(packageRoot, "sh-lib/rig/AgentsRigPortalTool.sh"), commandName],
                          input=json.dumps({"person": {"account": "ada", "tier": "tier-owner"}, "role": "", "arguments": askArguments}), capture_output=True, text=True)


def readPlan(sessionId):
    runResult = askTool("stop-plan", device=sessionId)
    frameData = json.loads(runResult.stdout) if runResult.returncode == 0 else {}
    if frameData.get("command") != "stop-plan":
        check("stop-plan answers for %s" % sessionId, (runResult.returncode, runResult.stderr[-600:]), (0, ""))
        return {"id": None, "runs": []}
    return frameData["arguments"]


def storeNow():
    ## every folder and file of the stores, name by name and byte by byte
    storeData = {}
    for folderPath, folderNames, fileNames in os.walk(agentsRoot):
        for folderName in folderNames:
            storeData[os.path.relpath(os.path.join(folderPath, folderName), agentsRoot)] = None
        for fileName in fileNames:
            with open(os.path.join(folderPath, fileName), "rb") as fileStream:
                storeData[os.path.relpath(os.path.join(folderPath, fileName), agentsRoot)] = fileStream.read()
    return storeData


def changedSince(storeBefore):
    storeAfter = storeNow()
    return sorted(pathName for pathName in set(storeBefore) | set(storeAfter) if storeBefore.get(pathName, "absent") != storeAfter.get(pathName, "absent"))


def runItem(runName, routineName, stateName):
    return {"run": runName, "member": "keeper-x", "routine": routineName, "started": "2026-11-20 10:00 +0200", "state": stateName}


storeBefore = storeNow()
planData = readPlan("s-plan")
planRuns = sorted(planData["runs"], key=lambda itemData: itemData["run"])
check("two live runs, one in a wait and one working", planRuns, [runItem("box-wait", "", "waiting"), runItem("s-plan", 'Ночной "обход"', "working")])
check("the frame holds the id and the runs, and no more", (planData["id"], sorted(planData)), ("s-plan", ["id", "runs"]))
check("a finished run beside a live one is not named, nor one that has not started", [itemData["run"] for itemData in planRuns if itemData["run"] in ("box-done", "box-soon")], [])
check("a closed session is answered with no run", readPlan("s-closed"), {"id": "s-closed", "runs": []})
check("so is a session with no record at all", readPlan("s-bare"), {"id": "s-bare", "runs": []})
for wrongId in ("s-none", "", "../s-plan"):
    runResult = askTool("stop-plan", device=wrongId)
    check("an id nobody has is refused: %r" % wrongId, (runResult.returncode, runResult.stdout, runResult.stderr.strip()), (1, "", "no such session"))
check("and nothing is written, marked or signalled by the read", changedSince(storeBefore), [])

stopResult = askTool("execute-action", action="stop", device="s-plan")
markedRuns = sorted(os.path.basename(os.path.dirname(markName)) for markName in glob.glob(os.path.join(agentsRoot, "sessions/*/dismissed")))
check("a real stop then marks the runs the plan named, and no other", (stopResult.returncode, markedRuns), (0, [itemData["run"] for itemData in planRuns]))
storeBefore = storeNow()
check("a run that has not ended is still reached after the stop", sorted(itemData["run"] for itemData in readPlan("s-plan")["runs"]), ["box-wait", "s-plan"])
check("and that read writes nothing either", changedSince(storeBefore), [])

print("AgentsRigPortalStopPlanCheck: %d passed, %d failed" % (caseCounts["PASS"], caseCounts["FAIL"]))
sys.exit(1 if caseCounts["FAIL"] else 0)
