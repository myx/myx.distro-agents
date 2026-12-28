#!/usr/bin/env python3
## AgentsRigPortalStatisticsCheck.py <package> -- the cases of AgentsRigPortalStatisticsCheck.test.sh, which makes the scratch workspace. One line a case, and exit 1 with any failed.

import json
import os
import subprocess
import sys

caseCounts = {"PASS": 0, "FAIL": 0}


def check(caseText, gotValue, wantValue):
    caseWord = "PASS" if gotValue == wantValue else "FAIL"
    caseCounts[caseWord] += 1
    print("  %s  %s" % (caseWord, caseText) + ("" if caseWord == "PASS" else "\n        got:  %r\n        want: %r" % (gotValue, wantValue)), flush=True)


def askTool(commandName, commandArguments, tierWord="owner"):
    ## the arguments of the frame and the log, or the exit status and the last line of the reason
    runResult = subprocess.run(["bash", os.path.join(sys.argv[1], "sh-lib/rig/AgentsRigPortalTool.sh"), commandName],
                               input=json.dumps({"person": {"account": "the-" + tierWord, "tier": "tier-" + tierWord}, "role": "", "arguments": commandArguments}), capture_output=True, text=True)
    if runResult.returncode != 0:
        return runResult.returncode, (runResult.stderr.strip().splitlines() or [""])[-1]
    return json.loads(runResult.stdout)["arguments"], runResult.stderr


def callStatistics(callName, callValues={}):
    answerData = askTool("part-call", {"part": "statistics", "call": callName, "values": callValues})
    return answerData[0]["blocks"] if isinstance(answerData[0], dict) else answerData


partsAnswer, partsLog = askTool("parts-read", {})
if not isinstance(partsAnswer, dict):
    sys.exit("the parts could not be read: %s" % partsLog)
partsById = {partData["id"]: partData for partData in partsAnswer["parts"]}
fieldsByCall = {callData["call"]: callData["fields"] for callData in partsById["lines"]["described"]}
check("the fields of a call are read off its line of the help, in its order, without the member who calls", fieldsByCall.get("draw"), [
    {"name": "place", "kind": "text", "label": "Place", "required": True},
    {"name": "as", "kind": "choice", "label": "As", "required": True, "options": ["red", "dark-blue"]},
    {"name": "since-day", "kind": "text", "label": "Since day (date)", "required": False},
    {"name": "wide", "kind": "flag", "label": "Wide", "required": False},
    {"name": "copies", "kind": "number", "label": "Copies (n)", "required": False},
    {"name": "note", "kind": "text", "label": "Note", "required": False}])
check("a line with no options gives a call with no fields", fieldsByCall.get("bare"), [])
check("a call whose line cannot be read whole, is not there or stands outside the project is not described, and one with no purpose neither", sorted(fieldsByCall), ["bare", "draw"])
check("the log names each such call", [callName for callName in ("either", "many", "nested", "twice", "always", "absent", "outside", "climbing", "nofile") if "lines: the syntax of %s " % callName not in partsLog], [])

statisticsPart = partsById["statistics"]
check("the part describes two calls of the tooling", [(callData["call"], callData["mode"], [fieldData["name"] for fieldData in callData["fields"]]) for callData in statisticsPart["described"]],
      [("tokens", "read", ["by", "since", "until", "member", "routine", "preset", "credential", "average", "share", "cache"]), ("routines", "read", ["routine"])])
check("the part is for the owner alone", [partData["id"] for partData in askTool("parts-read", {}, "admin")[0]["parts"]], [])

plainColumns = [{"label": "Runs", "kind": "number"}, {"label": "In", "kind": "number"}, {"label": "Cache read", "kind": "number"}, {"label": "Cache write", "kind": "number"}, {"label": "Out", "kind": "number"}]
check("the tokens are a table under the key they are summed by", callStatistics("tokens", {"by": "member"}),
      [{"kind": "table", "title": "Tokens", "columns": [{"label": "Member", "kind": "text"}, *plainColumns], "rows": [["magic-devops", 1, 30, 60, 10, 7], ["magic-tester", 2, 110, 50, 10, 25]]}])
check("a value left empty or off is not sent", callStatistics("tokens", {"by": "member", "since": None, "member": "", "share": False}), callStatistics("tokens", {"by": "member"}))
check("the values narrow the rows, and each option brings its columns", callStatistics("tokens", {"by": "member", "since": "2026-10-19", "member": "magic-tester", "average": True, "share": True, "cache": True}),
      [{"kind": "table", "title": "Tokens", "columns": [{"label": "Member", "kind": "text"}, *plainColumns, {"label": "Cache hit, %", "kind": "number"}, {"label": "Share, %", "kind": "number"}, {"label": "Of the largest, %", "kind": "number"}], "rows": [["magic-tester", 1, 10, 0, 0, 5, 0, 100, 100]]}])
check("no row is said in words", callStatistics("tokens", {"by": "member", "member": "nobody"}), [{"kind": "message", "level": "info", "text": "Nothing is recorded for this."}])
routineRow = callStatistics("routines", {"routine": "rb.routine.md"})
check("one routine is a table of one row", [[columnData["label"] for columnData in routineRow[0]["columns"]][:5], [rowCells[:5] for rowCells in routineRow[0]["rows"]]], [["Routine", "Runs", "Succeeded", "Failed", "Running"], [["rb.routine.md", 1, 1, 0, 0]]])
check("every row has a cell a column", {len(rowCells) - len(tableBlock["columns"]) for tableBlock in callStatistics("routines") for rowCells in tableBlock["rows"]}, {0})
homeBlocks = callStatistics("home")
check("the part opens with a form of each call and the tokens by member", [(blockData["kind"], blockData.get("call", blockData.get("title"))) for blockData in homeBlocks], [("form", "tokens"), ("form", "routines"), ("table", "Tokens by member")])

check("the reason of the operation reaches the person", callStatistics("tokens", {"by": "member", "since": "soon"}), (1, "a date is YYYY-MM-DD: soon"))
check("so does a routine with no run", callStatistics("routines", {"routine": "none.md"})[0], 1)
check("a value of two lines, and one that would be read as an option, are refused", [callStatistics("tokens", {"by": "member", "member": "a\n--share"}), callStatistics("routines", {"routine": "--rebuild-stats"})], [(1, "member is a text of one line"), (1, "routine cannot start with -")])
check("a value the call does not have is not passed on", callStatistics("tokens", {"by": "member", "team-member": "magic-tester", "rebuild": True}), callStatistics("tokens", {"by": "member"}))
check("a value is data and never a command", callStatistics("tokens", {"by": "member", "member": "$( touch x ) ' \" \\"}), callStatistics("tokens", {"by": "member", "member": "nobody"}))
check("and nothing was made of it", os.path.exists("x"), False)
with open(os.path.join(os.environ["MMDAPP"], "source/farm/web-syntax/portal/access.list"), "a", encoding="utf-8") as accessStream:
    accessStream.write("user:the-owner\trequires\trole:plain\n")
check("a role that hides it hides it from the owner too, and no other part", [partData["id"] for partData in askTool("parts-read", {})[0]["parts"]], ["lines"])
check("and its calls are none", callStatistics("routines")[0], 1)

print("%d PASS, %d FAIL" % (caseCounts["PASS"], caseCounts["FAIL"]))
sys.exit(1 if caseCounts["FAIL"] else 0)
