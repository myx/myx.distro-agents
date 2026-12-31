## AgentsRigPortalSubsystemCheck.py <package> <scratch folder> -- the cases of AgentsRigPortalSubsystemCheck.test.sh, which makes the workspace, the toolings and the environment.
import json
import os
import subprocess
import sys
import time

rigPackage, rigFolder = sys.argv[1:3]
passCount = failCount = 0


def check(caseName, gotValue, wantValue):
    global passCount, failCount
    if gotValue == wantValue:
        passCount += 1
        print("  PASS  %s" % caseName)
    else:
        failCount += 1
        print("  FAIL  %s\n        got:  %r\n        want: %r" % (caseName, gotValue, wantValue))


def runTool(commandName, argumentData, toolOrigin="whole"):
    originFolder = os.path.join(rigFolder, toolOrigin)
    runResult = subprocess.run(["bash", os.path.join(originFolder, "myx/myx.distro-agents/sh-lib/rig/AgentsRigPortalTool.sh"), commandName], env=dict(os.environ, MDLT_ORIGIN=originFolder, MDLT_OPTION="--run-from-path " + originFolder), input=json.dumps({"person": {"account": "ivy", "tier": "tier-owner"}, "role": "", "arguments": argumentData}), capture_output=True, text=True)
    if runResult.returncode:
        return runResult.returncode, runResult.stderr.strip().split("\n")[-1]
    return json.loads(runResult.stdout)


def runRunner(*runnerWords):
    return json.loads(subprocess.run([sys.executable, "-B", os.path.join(rigFolder, "whole/myx/myx.distro-source/sh-lib/runner/SourceRunner.py"), *runnerWords], capture_output=True, text=True).stdout)


## the record of a task once it has ended, or nothing for no task
def readEnded(startFrame):
    taskId = startFrame["arguments"].get("task", "") if isinstance(startFrame, dict) else ""
    for _ in range(240 if taskId else 0):
        taskData = runRunner("--task-read", taskId)
        if taskData["state"] not in ("waiting", "running"):
            return taskData
        time.sleep(.25)
    return {}


def toldTools():
    with open(os.path.join(rigFolder, "local.calls"), encoding="utf-8") as callsFile:
        return callsFile.read().splitlines()


listFrame = runTool("subsystem-list", {})
check("each is listed with its state, why it has no command of its own, and what may be done with it", listFrame, {"command": "subsystem-names", "arguments": {"isMissing": False, "entries": [
    {"name": ".local", "state": "installed", "role": "base", "acts": []},
    {"name": "system", "state": "installed", "role": "shared", "acts": []},
    {"name": "deploy", "state": "missing", "role": "", "acts": ["install"]},
    {"name": "source", "state": "installed", "role": "runner", "acts": ["update"]},
    {"name": "remote", "state": "missing", "role": "", "acts": ["install"]},
    {"name": "agents", "state": "installed", "role": "console", "acts": ["update"]}]}})
os.makedirs(os.path.join(os.environ["MMDAPP"], ".local/myx/myx.distro-remote/sh-scripts"))
check("one that is installed is updated or uninstalled, in this order", [entryData["acts"] for entryData in runTool("subsystem-list", {})["arguments"]["entries"] if entryData["name"] == "remote"], [["update", "uninstall"]])
os.removedirs(os.path.join(os.environ["MMDAPP"], ".local/myx/myx.distro-remote/sh-scripts"))
bareFrame = runTool("subsystem-list", {}, "sourceless")
check("with nothing that runs tasks it says so, and offers no act", (bareFrame["arguments"]["isMissing"], [entryData["acts"] for entryData in bareFrame["arguments"]["entries"]]) if isinstance(bareFrame, dict) else bareFrame, (True, [[]] * 6))

check("the manual of one is read, with the address it is taken from", runTool("subsystem-read", {"name": "source"}), {"command": "subsystem-text", "arguments": {"name": "source", "repository": "git@rig.example:tools/source.git", "text": "# The source\n\nIt says \"take in\"."}})
check("one that is not there, a path and no name are refused", [runTool("subsystem-read", {"name": subsystemName}) for subsystemName in ("none", "../agents", "")], [(1, "no such subsystem")] * 3)

check("an act that is not offered, one there is not and a name there is not are refused", [runTool("subsystem-run", {"name": subsystemName, "act": actName}) for subsystemName, actName in (("remote", "uninstall"), ("agents", "uninstall"), ("source", "uninstall"), ("system", "update"), ("deploy", "wipe"), ("none", "install"), ("all", "install"), ("", ""))],
      [(1, "uninstall is not offered for remote, which is missing"), (1, "agents is the console that asks, and is not uninstalled from itself"), (1, "source runs the tasks of the Hub, and is not uninstalled from it"),
       (1, "system is shared by source and deploy and has no command of its own: it is updated with all the others"), (1, "no such act"), (1, "no such subsystem"), (1, "no such subsystem"), (1, "no such act")])
check("with nothing that runs tasks an act is refused", runTool("subsystem-run", {"name": "deploy", "act": "install"}, "sourceless"), (1, "not installed beside this package: myx.distro-source, which runs the tasks"))
check("and none of them left a task or told the tools a thing", (runRunner("--task-list"), toldTools()), ([], []))

installFrame = runTool("subsystem-run", {"name": "deploy", "act": "install"})
check("an install is the frame deploy-task, and names its task alone", (installFrame["command"], list(installFrame["arguments"])) if isinstance(installFrame, dict) else installFrame, ("deploy-task", ["task"]))
installTask = readEnded(installFrame)
check("it runs on the line of the deploys under the name of the person, and is no deploy of a project", [installTask.get(factName) for factName in ("line", "name", "action", "trigger", "by", "state", "projects")], ["deploy", "Install deploy", "subsystem-install", "hub", "ivy", "done", None])
check("an update is the install once more, and all are updated as one", [readEnded(runTool("subsystem-run", {"name": subsystemName, "act": "update"})).get("name") for subsystemName in ("agents", "all")], ["Update agents", "Update all subsystems"])
check("the local tools were told each of them, in their order", toldTools(), ["--install-distro-deploy", "--install-distro-agents", "--upgrade-installed-tools"])
open(os.path.join(rigFolder, "fails"), "w").close()
failedTask = readEnded(runTool("subsystem-run", {"name": "remote", "act": "install"}))
check("an install that fails is a failed task, with what it said", (failedTask.get("state"), "the local tools are told: --install-distro-remote" in runRunner("--task-output", failedTask["id"], "-65536")["text"] if failedTask else None), ("failed", True))

runRunner("--line-list") and subprocess.run([sys.executable, "-B", os.path.join(rigFolder, "whole/myx/myx.distro-source/sh-lib/runner/SourceRunner.py"), "--line-set", "build", "queue"], capture_output=True)
buildTask = subprocess.run([sys.executable, "-B", os.path.join(rigFolder, "whole/myx/myx.distro-source/sh-lib/runner/SourceRunner.py"), "--task-put", "build", "--fact", "name=Build", "--", "/bin/sleep", "20"], stdin=subprocess.DEVNULL, capture_output=True, text=True).stdout.strip()
check("while a build runs an act is refused, for it changes the tools of the build", runTool("subsystem-run", {"name": "remote", "act": "install"}), (1, "a build is under way, and it uses these tools: ask again when the line build is empty"))
subprocess.run([sys.executable, "-B", os.path.join(rigFolder, "whole/myx/myx.distro-source/sh-lib/runner/SourceRunner.py"), "--task-stop", buildTask, "ivy"], capture_output=True)
readEnded({"arguments": {"task": buildTask}})

commandRows = dict((rowText.split("\t")[0], rowText.rstrip("\n").split("\t")[1:]) for rowText in open(os.path.join(rigPackage, "sh-lib/rig/rig-portal-commands.list"), encoding="utf-8") if rowText.startswith("subsystem-"))
check("who administers the rig reads them, and the owner alone changes them", commandRows, {"subsystem-list": ["tool", "tier-admin", "rig", "look", "hub-subsystems"], "subsystem-read": ["tool", "tier-admin", "rig", "look", "hub-subsystems"], "subsystem-run": ["tool", "tier-owner", "rig", "own", "hub-subsystems"]})
check("the feature is declared", [rowText.split("\t")[2:4] for rowText in open(os.path.join(rigPackage, "sh-lib/rig/rig-portal-features.list"), encoding="utf-8") if rowText.startswith("feature\thub-subsystems\t")], [["everyone", "tier-admin"]])

if failCount:
    print("RIG_PORTAL_SUBSYSTEM: FAILED (%d of %d)" % (failCount, passCount + failCount))
    sys.exit(1)
print("RIG_PORTAL_SUBSYSTEM: OK (%d cases, offline)" % passCount)
