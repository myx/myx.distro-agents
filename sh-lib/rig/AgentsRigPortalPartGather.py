#!/usr/bin/env python3
## AgentsRigPortalPartGather.py <place> -- what every part brings to one place (`inbox`, `dashboard` or `directory`), for the operation `--part-gather` (AgentsTools.OpPart.exec.include).
## Two lines on stdin: the object that AgentsRigPortalTool.sh takes, which names the person, and the frame `parts` of that person. On stdout the frame `parts-gathered`: {place, parts}, each part as it came,
## with `answer`, the arguments of the frame `part-result`, or `fault`, why there is none, where it names a call for that place.
## The parts are asked side by side, PART_CALLS at once, so one that is slow holds up no other. Each has the limits of `part-call`. Standard library only.

import concurrent.futures
import json
import os
import subprocess
import sys

## as many as the service lets run at once (AgentsRigPortalApi.py)
PART_CALLS = 8
placeWord = sys.argv[1]
askInput, partsFrame = json.loads(sys.stdin.readline()), json.loads(sys.stdin.readline())


def gatherPart(onePart):
    if not onePart.get(placeWord):
        return
    callInput = dict(askInput, arguments={"part": onePart["id"], "call": onePart[placeWord], "values": {}})
    callRun = subprocess.run(["bash", os.path.join(os.path.dirname(os.path.abspath(__file__)), "AgentsRigPortalTool.sh"), "part-call"], input=json.dumps(callInput), capture_output=True, text=True, errors="replace")
    if callRun.returncode == 1:
        onePart["fault"] = (callRun.stderr.strip().splitlines() or ["it was refused"])[-1]
    elif callRun.returncode:
        ## the text of a program that broke names paths of the host, so it goes where a fault goes
        sys.stderr.write(callRun.stderr)
        onePart["fault"] = "its program failed"
    else:
        try:
            onePart["answer"] = json.loads(callRun.stdout)["arguments"]
        except ValueError:
            onePart["fault"] = "it answered in a form that cannot be read"


with concurrent.futures.ThreadPoolExecutor(PART_CALLS) as partPool:
    list(partPool.map(gatherPart, partsFrame["arguments"]["parts"]))
print(json.dumps({"command": "parts-gathered", "arguments": {"place": placeWord, "parts": partsFrame["arguments"]["parts"]}}, ensure_ascii=False, separators=(",", ":")))
