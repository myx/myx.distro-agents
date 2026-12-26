#!/usr/bin/env python3
## AgentsRigPortalTasksCheck.py <origin> <scratch folder> -- the cases of AgentsRigPortalTasksCheck.test.sh, which makes the scratch workspace. One line a case, and exit 1 with any failed.

import json
import os
import shutil
import signal
import subprocess
import sys
import time

originFolder, scratchFolder = sys.argv[1:3]
rigFolder = os.path.join(originFolder, "myx/myx.distro-agents/sh-lib/rig")
runnerPath = os.path.join(originFolder, "myx/myx.distro-source/sh-scripts/DistroSourceRunner.fn.sh")
caseCounts = {"PASS": 0, "FAIL": 0}


def check(caseText, gotValue, wantValue):
    caseWord = "PASS" if gotValue == wantValue else "FAIL"
    caseCounts[caseWord] += 1
    print("  %s  %s" % (caseWord, caseText) + ("" if caseWord == "PASS" else "\n        got:  %r\n        want: %r" % (gotValue, wantValue)), flush=True)


def askTool(commandName, commandArguments, originPath=originFolder):
    ## the frame, or the exit status and the last line of the reason
    runResult = subprocess.run(["bash", os.path.join(rigFolder, "AgentsRigPortalTool.sh"), commandName], input=json.dumps({"person": {"account": "boss", "tier": "tier-owner"}, "role": "", "arguments": commandArguments}),
                               capture_output=True, text=True, env=dict(os.environ, MDLT_ORIGIN=originPath))
    if runResult.returncode != 0:
        return runResult.returncode, (runResult.stderr.strip().splitlines() or [""])[-1]
    answerData = json.loads(runResult.stdout)
    return answerData["command"], answerData["arguments"]


def callRunner(*runnerWords):
    return subprocess.run(["bash", runnerPath, *runnerWords], stdin=subprocess.DEVNULL, capture_output=True, text=True, check=True).stdout.strip()


def putTask(lineName, scriptText):
    scriptPath = os.path.join(scratchFolder, "script-%d.sh" % time.monotonic_ns())
    with open(scriptPath, "w", encoding="utf-8") as scriptFile:
        scriptFile.write("#!/usr/bin/env bash\n" + scriptText + "\n")
    os.chmod(scriptPath, 0o700)
    return callRunner("--task-put", lineName, "--fact", "name=A task", "--", scriptPath)


def waitState(taskName, stateName):
    for waitTurn in range(150):
        taskData = json.loads(callRunner("--task-read", taskName))
        if taskData["state"] == stateName:
            return taskData
        time.sleep(0.1)
    raise AssertionError("never came: %s of %s, it is %s" % (stateName, taskName, taskData["state"]))


print("-- 1. what is read --")
check("a rig with no task", askTool("tasks-read", {}), ("task-items", {"lines": [], "tasks": [], "next": None}))
callRunner("--line-set", "build", "queue")
goPath = os.path.join(scratchFolder, "go")
firstTask = putTask("build", 'printf "one “two”\\n" ; while [ ! -e "%s" ] ; do sleep 0.1 ; done ; printf "three\\n"' % goPath)
secondTask = putTask("build", "exec sleep 60")
waitState(firstTask, "running")
answerName, answerData = askTool("tasks-read", {})
check("the lines", [(lineData["name"], lineData["way"]) for lineData in answerData["lines"]], [("build", "queue")])
check("the tasks", sorted((taskData["id"], taskData["state"], taskData["name"]) for taskData in answerData["tasks"]), sorted([(firstTask, "running", "A task"), (secondTask, "waiting", "A task")]))

check("older ones than the first there are none", askTool("tasks-read", {"before": min(firstTask, secondTask)})[1], {"lines": answerData["lines"], "tasks": [], "next": None})
check("one is named, and one is gone", [taskData["id"] for taskData in askTool("tasks-read", {"before": min(firstTask, secondTask), "tasks": firstTask + " action-absent"})[1]["tasks"]], [firstTask])
check("a wrong name is refused", [askTool("tasks-read", taskWords) for taskWords in ({"before": "../lines"}, {"tasks": "a;b"})], [(1, "no such task")] * 2)

print("-- 2. output --")
firstText = "one “two”\n"
for waitTurn in range(50):
    answerName, answerData = askTool("task-output", {"task": firstTask, "position": 0})
    if answerData["text"]:
        break
    time.sleep(0.1)
check("from the start, and more may come", (answerName, answerData), ("task-text", {"task": firstTask, "position": 0, "text": firstText, "next": len(firstText.encode()), "isMore": True}))
open(goPath, "w").close()
waitState(firstTask, "done")
check("on from there, to the end", askTool("task-output", {"task": firstTask, "position": answerData["next"]})[1], {"task": firstTask, "position": len(firstText.encode()), "text": "three\n", "next": len(firstText.encode()) + 6, "isMore": False})
check("a wrong position is refused", [askTool("task-output", {"task": firstTask, "position": positionValue}) for positionValue in (-1, "x", "", "1 2", '0","text":"', "007")], [(1, "no such position")] * 6)
check("a wrong name is no task", [askTool("task-output", {"task": taskName, "position": 0}) for taskName in ("", "../lines", "--task-list", "a b", 'x"')], [(1, "no such task")] * 5)
check("neither is one that is not there", askTool("task-output", {"task": "action-20260101T000000Z-0a1b2c3d", "position": 0}), (1, "no such task: action-20260101T000000Z-0a1b2c3d"))

print("-- 3. a stop --")
waitState(secondTask, "running")
answerName, answerData = askTool("task-stop", {"task": secondTask})
check("a stop answers with the task, and says who stopped it", (answerName, answerData["id"], answerData["state"], answerData["reason"]), ("task-item", secondTask, "stopped", "stopped by boss"))
check("what the record of the runner says too", waitState(secondTask, "stopped")["reason"], "stopped by boss")
check("an ended task is not stopped", askTool("task-stop", {"task": secondTask}), (1, "the task has ended: it is stopped"))
check("a stop of no task", askTool("task-stop", {}), (1, "no such task"))
emptyOrigin = os.path.join(scratchFolder, "origin")
for folderName in ("rig", "harness"):
    shutil.copytree(os.path.join(originFolder, "myx/myx.distro-agents/sh-lib", folderName), os.path.join(emptyOrigin, "myx/myx.distro-agents/sh-lib", folderName))
check("a rig with no runner is a fault, and no refusal", [askTool(commandName, {"task": secondTask, "position": 0}, emptyOrigin)[0] for commandName in ("tasks-read", "task-output", "task-stop")], [2, 2, 2])

print("-- 4. the service starts what waits --")
heldPath = os.path.join(scratchFolder, "held")
heldTask = putTask("build", 'echo "$PPID $$" > "%s.new" ; mv "%s.new" "%s" ; exec sleep 60' % ((heldPath,) * 3))
waitingTask = putTask("build", "echo it ran")
while not os.path.exists(heldPath):
    time.sleep(0.1)
## as after a restart of the host: no process of the line is left, its keeper first
with open(heldPath, encoding="utf-8") as heldFile:
    for processText in heldFile.read().split():
        os.kill(int(processText), signal.SIGKILL)
check("before it, the task waits", json.loads(callRunner("--task-read", waitingTask))["state"], "waiting")
for programName in ("model.sh", "tool.sh"):
    open(os.path.join(scratchFolder, programName), "w").close()
serviceProcess = subprocess.Popen(
    [sys.executable, "-B", os.path.join(rigFolder, "AgentsRigPortalService.py"), "--listen", "127.0.0.1:0", "--path", "/api", "--commands", os.path.join(rigFolder, "rig-portal-commands.list"),
     "--state-root", os.path.join(scratchFolder, "state"), "--model-program", os.path.join(scratchFolder, "model.sh"), "--tool-program", os.path.join(scratchFolder, "tool.sh"), "--runner-program", runnerPath],
    stdout=subprocess.DEVNULL)
try:
    check("with it, the task runs to its end", waitState(waitingTask, "done")["state"], "done")
    check("and the lost one is closed", json.loads(callRunner("--task-read", heldTask))["state"], "unknown")
finally:
    serviceProcess.kill()

print("%d PASS, %d FAIL" % (caseCounts["PASS"], caseCounts["FAIL"]))
sys.exit(1 if caseCounts["FAIL"] else 0)
