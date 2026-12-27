#!/usr/bin/env python3
## AgentsRigPortalPartsCheck.py <package> -- the cases of AgentsRigPortalPartsCheck.test.sh, which makes the scratch workspace. One line a case, and exit 1 with any failed.

import glob
import json
import os
import shutil
import subprocess
import sys
import time

rigFolder = os.path.join(sys.argv[1], "sh-lib/rig")
sourceFolder = os.path.join(os.environ["MMDAPP"], "source/farm")
sys.path.insert(0, rigFolder)
import AgentsRigPortalApi as portalApi

caseCounts = {"PASS": 0, "FAIL": 0}


def check(caseText, gotValue, wantValue):
    caseWord = "PASS" if gotValue == wantValue else "FAIL"
    caseCounts[caseWord] += 1
    print("  %s  %s" % (caseWord, caseText) + ("" if caseWord == "PASS" else "\n        got:  %r\n        want: %r" % (gotValue, wantValue)), flush=True)


def askTool(commandName, accountName, tierName, commandArguments, roleName=""):
    ## the arguments of the frame, or the exit status and the last line of the reason
    runResult = subprocess.run(["bash", os.path.join(rigFolder, "AgentsRigPortalTool.sh"), commandName],
                               input=json.dumps({"person": {"account": accountName, "tier": tierName}, "role": roleName, "arguments": commandArguments}), capture_output=True, text=True)
    if runResult.returncode != 0:
        return runResult.returncode, (runResult.stderr.strip().splitlines() or [""])[-1]
    return json.loads(runResult.stdout)["arguments"]


def partsOf(accountName, tierName, roleName=""):
    answerData = askTool("parts-read", accountName, tierName, {}, roleName)
    return {partData["id"]: partData["calls"] for partData in answerData["parts"]} if isinstance(answerData, dict) else answerData


def callPart(accountName, tierName, partName, callName, partValues={}):
    return askTool("part-call", accountName, tierName, {"part": partName, "call": callName, "values": partValues})


def logRows():
    rowList = []
    for logFile in sorted(glob.glob(os.path.join(os.environ["MMDAPP"], ".local/agents/portal-parts.*.log"))):
        with open(logFile, encoding="utf-8") as logStream:
            rowList += [logLine.rstrip("\n").split("\t")[1:] for logLine in logStream]
    return rowList


SET_CALL = {"call": "set", "mode": "write", "purpose": 'Sets the "gauge"', "fields": [
    {"name": "level", "kind": "choice", "label": "Level", "required": True, "options": ["low", "high"]},
    {"name": "note", "kind": "text", "label": "Note", "required": False}]}
SET_FORM = '<h2>How "far"</h2>\n<form-field name="level"></form-field>\n'
GAUGE, METER, NOTES = {"gauge": ["home", "set"]}, {"meter": ["home", "waiting", "turn"]}, {"notes": ["home"]}
check("the owner opens every part with every call, one that names a folder outside or none at all is passed over", partsOf("boss", "tier-owner"), {"gauge": ["home", "set", "reset"], "meter": [*METER["meter"], "totals"], **NOTES})
ownerParts = askTool("parts-read", "boss", "tier-owner", {})["parts"]
check("a part says its name, its icon and the call that opens it; of two with one id the first stays", [partData for partData in ownerParts if partData["id"] == "gauge"], [{"id": "gauge", "name": 'The "gauge"', "icon": "line", "start": "home", "calls": ["home", "set", "reset"], "described": [SET_CALL, {"call": "reset", "mode": "write", "purpose": "Starts again", "fields": []}], "forms": {"set": SET_FORM}}])
check("a part that describes no call says so", [partData["described"] for partData in ownerParts if partData["id"] == "notes"], [[]])
meterShows = [{rowName: partData.get(rowName) for rowName in ("inbox", "dashboard", "directory")} for partData in ownerParts + askTool("parts-read", "hal", "tier-client", {})["parts"] if partData["id"] == "meter"]
check("a part names the first reading call for the inbox, the dashboard and the directory, and only to those who may make it", meterShows, [{"inbox": "waiting", "dashboard": "totals", "directory": "home"}, {"inbox": "waiting", "dashboard": None, "directory": "home"}])
clientRun = subprocess.run(["bash", os.path.join(rigFolder, "AgentsRigPortalTool.sh"), "parts-read"], input=json.dumps({"person": {"account": "hal", "tier": "tier-client"}, "role": "", "arguments": {}}), capture_output=True, text=True)
check("a template goes only with a call the person may make, and one too long for a form does not go at all", [partData.get("forms") for partData in ownerParts + askTool("parts-read", "hal", "tier-client", {})["parts"] if partData["id"] == "meter"], [{"totals": SET_FORM}, None])
check("the log blames the row of a call that writes, and no row of a call the person may not make", [logLine.split(": meter: ")[1] for logLine in clientRun.stderr.splitlines() if ": meter: " in logLine], ["the call turn writes, so the inbox cannot use it: passed over", "the form of home is no file of at most 8192 bytes: passed over"])
check("the log names a template that is outside its project or not there", sorted(logLine.split(": gauge: ")[1] for logLine in clientRun.stderr.splitlines() if ": gauge: the form" in logLine), ["the form of home is no file of at most 8192 bytes: passed over"])
check("a part that brings nothing says nothing of it", [set(partData) & {"inbox", "dashboard", "directory"} for partData in ownerParts if partData["id"] != "meter"], [set(), set()])
check("a call is described to those who may make it, without a field that is wrong", [partData["described"] for partData in askTool("parts-read", "hal", "tier-client", {})["parts"] if partData["id"] == "gauge"], [[SET_CALL]])
check("a client of the team opens the parts of every product, without the call of an admin", partsOf("hal", "tier-client"), {**GAUGE, **METER, **NOTES})
check("a lower tier for a product counts before the team tier", partsOf("gil", "tier-client"), {**METER, **NOTES})
check("an admin of one product has its part whole, and no part of another", partsOf("ada", "tier-contact"), {"gauge": ["home", "set", "reset"], **NOTES})
check("a role in one product shows the parts of that product alone", [partsOf("hal", "tier-client", "product:zeta"), partsOf("boss", "tier-owner", "product:rmm2")], [METER, {"gauge": ["home", "set", "reset"]}])
check("a contact with no product opens the part for contacts, a stranger none", [partsOf("ben", "tier-contact"), partsOf("stranger", "tier-moot")], [NOTES, {}])

homeAnswer = callPart("ada", "tier-contact", "gauge", "home", {"line": "$( touch x ) \" \\ '"})
check("a call gives the program the call, the tier held for the product, and the values as data", (homeAnswer["blocks"], homeAnswer["given"]["arguments"]["values"]), ([{"kind": "text", "text": "home tier-admin"}], {"line": "$( touch x ) \" \\ '"}))
check("a call that reads is not logged", logRows(), [])
check("a part the person may not open is refused as one that is not there", [callPart("ben", "tier-contact", "gauge", "home"), callPart("boss", "tier-owner", "nothing", "home"), callPart("boss", "tier-owner", "escape", "home")], [(1, "no such part")] * 3)
check("and so is a call, and nothing of it is logged", [callPart("hal", "tier-client", "gauge", "reset"), callPart("boss", "tier-owner", "gauge", "other"), logRows()], [(1, "the part has no such call")] * 2 + [[]])
callPart("hal", "tier-client", "gauge", "set")
check("a write is logged before and after, with who, what and the line of the part", logRows(), [["asked", "hal", "gauge", "set"], ["done", "hal", "gauge", "set", "gauge set"]])
check("a refusal gives its reason, and is logged", (callPart("hal", "tier-client", "gauge", "set", {"line": "please-refuse"}), logRows()[-1]), ((1, 'the gauge is "sealed"'), ["refused", "hal", "gauge", "set", ""]))
check("a program that breaks is a fault, and is logged", (callPart("hal", "tier-client", "gauge", "set", {"line": "please-break"})[0], logRows()[-1]), (2, ["failed", "hal", "gauge", "set", ""]))

declareFile = os.path.join(sourceFolder, "web-two/project.inf")
with open(declareFile, encoding="utf-8") as declareStream:
    declareText = declareStream.read()
with open(declareFile, "w", encoding="utf-8") as declareStream:
    declareStream.write(declareText.replace("magic-team:portal-part:meter:data/portal", ""))
## source ingest makes the whole index anew
indexFolder = os.path.join(os.environ["MMDAPP"], ".local/system-index")
shutil.rmtree(indexFolder)
os.mkdir(indexFolder)
check("a part is gone with its declaration alone, once ingest has run", (partsOf("hal", "tier-client"), callPart("hal", "tier-client", "meter", "home")), ({**GAUGE, **NOTES}, (1, "no such part")))

hangProgram = os.path.join(os.environ["MMDAPP"], ".local/temp/hang.sh")
with open(hangProgram, "w", encoding="utf-8") as hangStream:
    hangStream.write("sleep 12 &\nsleep 12\n")
startMoment = time.time()
try:
    portalApi.runProgram([hangProgram], {}, 1)
    hangAnswer = "an answer"
except portalApi.ApiFault as faultError:
    hangAnswer = str(faultError)
check("a program that hangs is ended at the limit with what it started", (hangAnswer, time.time() - startMoment < 5), ("no answer in 1 seconds", True))

print("%d PASS, %d FAIL" % (caseCounts["PASS"], caseCounts["FAIL"]))
sys.exit(1 if caseCounts["FAIL"] else 0)
