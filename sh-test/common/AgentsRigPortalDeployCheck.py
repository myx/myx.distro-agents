## AgentsRigPortalDeployCheck.py <package> <what the stand-in for ssh was told> <tooling with no deploy package> <tooling with no source package> -- the cases of AgentsRigPortalDeployCheck.test.sh, which makes the workspace and the environment.
import json
import os
import re
import subprocess
import sys
import time

rigPackage = sys.argv[1]
passCount = failCount = 0


def check(caseName, gotValue, wantValue):
    global passCount, failCount
    if gotValue == wantValue:
        passCount += 1
        print("  PASS  %s" % caseName)
    else:
        failCount += 1
        print("  FAIL  %s\n        got:  %r\n        want: %r" % (caseName, gotValue, wantValue))


def runTool(commandName, argumentData, toolOrigin=os.environ["MDLT_ORIGIN"]):
    runResult = subprocess.run(["bash", os.path.join(toolOrigin, "myx/myx.distro-agents/sh-lib/rig/AgentsRigPortalTool.sh"), commandName], env=dict(os.environ, MDLT_ORIGIN=toolOrigin), input=json.dumps({"person": {"account": "ivy", "tier": "tier-admin"}, "role": "", "arguments": argumentData}), capture_output=True, text=True)
    if runResult.returncode:
        return runResult.returncode, runResult.stderr.strip().split("\n")[-1]
    return json.loads(runResult.stdout)


check("the list names each project that has a host, once, with how many it has", runTool("deploy-list", {}), {"command": "deploy-projects", "arguments": {"entries": [{"name": "rigrepo/bb-app", "targets": 2}]}})
check("with no deploy tooling it says so, and names no project", runTool("deploy-list", {}, sys.argv[3]), {"command": "deploy-projects", "arguments": {"entries": [], "isMissing": True}})

appFrame = runTool("deploy-read", {"name": "rigrepo/bb-app"})
appFacts = appFrame["arguments"] if isinstance(appFrame, dict) else {"refused": appFrame}
check("one project is the frame deploy-facts, by its name", (isinstance(appFrame, dict) and appFrame["command"], appFacts.get("name")), ("deploy-facts", "rigrepo/bb-app"))
check("its hosts", appFacts.get("hosts"), [{"target": "one.example:2222"}, {"target": "two.example:22"}])
check("what it uploads, and where to", appFacts.get("folders"), [{"folder": "data/web", "place": "/usr/local/www", "by": "rigrepo/bb-app"}])
check("its install steps in the order they run, each with the project it is from", appFacts.get("steps"), [{"script": "host/install/base.1.txt", "by": "rigrepo/aa-base"}, {"script": "host/install/app.1.txt", "by": "rigrepo/bb-app"}, {"script": "host/install/app.9.txt", "by": "rigrepo/bb-app"}])
check("a setting by its name alone", appFacts.get("settings"), [{"name": "RIG_PASS", "does": "create", "by": "rigrepo/aa-base"}])
check("and its value nowhere in the answer", isinstance(appFrame, dict) and "never-shown" not in json.dumps(appFrame), True)
check("the script made here, with its time", [(scriptData["kind"], 0 <= time.time() - scriptData["made"] < 600) for scriptData in appFacts.get("scripts", [])], [("full", True)])

hostNames = ("one.example:2222", "two.example:22")
check("the ssh key of each host is found, and its place is not told", appFacts.get("keys"), [{"target": hostName, "state": "found", "where": ""} for hostName in hostNames])
keyFolder = os.path.join(os.environ["HOME"], ".ssh")
os.rename(os.path.join(keyFolder, "client.key"), os.path.join(keyFolder, "away.key"))
check("a key that is missing names the folder it is looked for in", runTool("deploy-read", {"name": "rigrepo/bb-app"})["arguments"].get("keys"), [{"target": hostName, "state": "missing", "where": keyFolder} for hostName in hostNames])
os.rename(os.path.join(keyFolder, "away.key"), os.path.join(keyFolder, "client.key"))
check("what it requires", appFacts.get("requires"), [{"name": "aa-base"}])
check("with no deploy from here there is nothing to compare with", (appFacts.get("compare"), appFacts.get("changes"), appFacts.get("files")), ("none", [], []))

check("a project with nothing to deploy has every group, each empty", runTool("deploy-read", {"name": "rigrepo/cc-plain"}), {"command": "deploy-facts", "arguments": {"name": "rigrepo/cc-plain", "plan": "", "compare": "", "commit": "", "hosts": [], "folders": [], "steps": [], "settings": [], "scripts": [], "runs": [], "keys": [], "requires": [], "changes": [], "files": [], "uningested": [], "uncommitted": []}})
check("a project there is not, a path and no name are refused", [runTool("deploy-read", {"name": projectName}) for projectName in ("rigrepo/none", "../ws/source/rigrepo/bb-app", "")], [(1, "no such project")] * 3)


def runRunner(*runnerWords):
    return json.loads(subprocess.run([sys.executable, "-B", os.path.join(rigPackage, "../myx.distro-source/sh-lib/runner/SourceRunner.py"), *runnerWords], capture_output=True, text=True).stdout)


shownPlan = appFacts.get("plan", "")
check("a project with a host names its plan", bool(re.fullmatch("[0-9]+-[0-9]+", shownPlan)), True)
check("another plan, a way there is not, a project with no host and one there is not are refused", [runTool("deploy-start", dict({"name": "rigrepo/bb-app", "way": "steps", "plan": shownPlan}, **askedData)) for askedData in ({"plan": "1-1"}, {"way": "all"}, {"name": "rigrepo/cc-plain"}, {"name": "rigrepo/none"})],
      [(1, "the plan of rigrepo/bb-app is not the one that was shown, read it again"), (1, "no such way to deploy"), (1, "rigrepo/cc-plain names no host to deploy to"), (1, "no such project")])
check("and none of them left a task", runRunner("--task-list"), [])
startFrame = runTool("deploy-start", {"name": "rigrepo/bb-app", "way": "steps", "plan": shownPlan})
startedTask = startFrame["arguments"].get("task", "") if isinstance(startFrame, dict) else ""
check("the start is the frame deploy-task, and names its task alone", (isinstance(startFrame, dict) and startFrame["command"], list(startFrame["arguments"]) if isinstance(startFrame, dict) else startFrame, startedTask.startswith("action-")), ("deploy-task", ["task"], True))


## the record of a task once it has ended, or nothing for no task
def readEnded(taskId):
    taskData = {}
    for _ in range(240 if taskId else 0):
        taskData = runRunner("--task-read", taskId)
        if taskData["state"] not in ("waiting", "running"):
            break
        time.sleep(0.5)
    return taskData


taskData = readEnded(startedTask)
check("it is done, and its record names the person who asked, the way and the Hub", [taskData.get(factName) for factName in ("line", "state", "projects", "by", "action", "trigger")], ["deploy", "done", ["rigrepo/bb-app"], "ivy", "deploy-steps", "hub"])
startedRun = {"way": "steps", "state": "done", "by": "ivy"}
appRuns = runTool("deploy-read", {"name": "rigrepo/bb-app"})["arguments"].get("runs", [])
check("the project then names that deploy, with its task and the moment it ended", [(runData.pop("task"), 0 <= time.time() - runData.pop("at") < 600, runData) for runData in appRuns], [(startedTask, True, startedRun)])
sameFacts = runTool("deploy-read", {"name": "rigrepo/bb-app"})["arguments"]
check("right after a deploy nothing has changed", (sameFacts.get("compare"), sameFacts.get("changes"), sameFacts.get("files")), ("same", [], []))
check("a project in no git checkout says so, and names no file", (sameFacts.get("commit"), sameFacts.get("uncommitted")), ("none", []))
for gitWords in (["init"], ["add", "-A"], ["commit", "-m", "rig"]):
    subprocess.run(["git", "-C", os.path.join(os.environ["MMDAPP"], "source/rigrepo"), "-c", "user.name=rig", "-c", "user.email=rig@example.org"] + gitWords, check=True, capture_output=True)
with open(os.path.join(os.environ["MMDAPP"], "source/rigrepo/bb-app/lamp.txt"), "w", encoding="utf-8") as lampFile:
    lampFile.write("lit\n")
changedFacts = runTool("deploy-read", {"name": "rigrepo/bb-app"})["arguments"]
check("a file added since then is named as a change, and as one not taken in yet", (changedFacts.get("compare"), changedFacts.get("files"), {"file": "lamp.txt"} in changedFacts.get("uningested", [])), ("changed", [{"change": "added", "path": "lamp.txt"}], True))
check("and as one not committed yet", (changedFacts.get("commit"), changedFacts.get("uncommitted")), ("changed", [{"change": "added", "path": "lamp.txt"}]))
listEntry = runTool("deploy-list", {})["arguments"]["entries"][0]
check("and the list names it as the last one", (0 <= time.time() - listEntry.get("last", {}).pop("at", 0) < 600, listEntry), (True, {"name": "rigrepo/bb-app", "targets": 2, "last": startedRun}))
with open(sys.argv[2], encoding="utf-8") as callFile:
    callText = callFile.read()
check("each host was called once", [callText.count(hostName) for hostName in ("one.example", "two.example")], [1, 1])

checkFrames = [runTool("deploy-host-check", {"name": hostName}) for hostName in hostNames]
check("a host that answers is reached, and one that does not is unknown, each with the moment", [(checkFrame["command"], checkFrame["arguments"]["state"], 0 <= time.time() - checkFrame["arguments"]["at"] < 600) if isinstance(checkFrame, dict) else checkFrame for checkFrame in checkFrames], [("deploy-host", "reached", True), ("deploy-host", "unknown", True)])
with open(sys.argv[2], encoding="utf-8") as callFile:
    checkCalls = callFile.read()[len(callText):]
check("each is asked once, and runs nothing there", [(hostName in callLine, callLine.endswith(" true")) for hostName, callLine in zip(("one.example", "two.example"), checkCalls.splitlines())], [(True, True)] * 2)
check("a host that no project names is refused, and is not asked", ([runTool("deploy-host-check", {"name": hostName}) for hostName in ("one.example", "other.example:22", "")], open(sys.argv[2], encoding="utf-8").read()[len(callText):] == checkCalls), ([(1, "no such host")] * 3, True))

buildFrame = runTool("build-start", {"way": "ingest"})
buildTask = buildFrame["arguments"].get("task", "") if isinstance(buildFrame, dict) else ""
check("the start of an ingest is the frame build-task, and names its task alone", (isinstance(buildFrame, dict) and buildFrame["command"], list(buildFrame["arguments"]) if isinstance(buildFrame, dict) else buildFrame, buildTask.startswith("action-")), ("build-task", ["task"], True))
taskData = readEnded(buildTask)
check("it is done on the line build, and its record names the person who asked, the way and the Hub", [taskData.get(factName) for factName in ("line", "state", "by", "action", "trigger")], ["build", "done", "ivy", "build-ingest", "hub"])
taskCount = len(runRunner("--task-list"))
check("a way there is not is refused, and so is a workspace that cannot build", [runTool("build-start", {"way": "all"}), runTool("build-start", {}), runTool("build-start", {"way": "index"}, sys.argv[4])], [(1, "no such way to build")] * 2 + [(1, "not installed beside this package: myx.distro-source, which builds")])
subprocess.run([sys.executable, "-B", os.path.join(rigPackage, "../myx.distro-source/sh-lib/runner/SourceRunner.py"), "--task-put", "deploy", "--", "/bin/sleep", "20"], capture_output=True, check=True)
check("nor does one start while a deploy is under way", (runTool("build-start", {"way": "ingest"}), len(runRunner("--task-list")) - taskCount), ((1, "a deploy is under way, and it sends what is built: ask again when the line deploy is empty"), 1))

commandRows = dict((rowText.split("\t")[0], rowText.rstrip("\n").split("\t")[1:]) for rowText in open(os.path.join(rigPackage, "sh-lib/rig/rig-portal-commands.list"), encoding="utf-8") if rowText.startswith(("deploy-", "build-")))
check("all are for who administers the rig, and have a feature of their own, and only an own window starts one", commandRows, dict((commandName, ["tool", "tier-admin", "rig", windowKind, "hub-deploy"]) for commandName, windowKind in (("deploy-list", "look"), ("deploy-read", "look"), ("deploy-start", "own"), ("deploy-host-check", "own"), ("build-start", "own"))))
check("the feature is declared", [rowText.split("\t")[2:4] for rowText in open(os.path.join(rigPackage, "sh-lib/rig/rig-portal-features.list"), encoding="utf-8") if rowText.startswith("feature\thub-deploy\t")], [["everyone", "tier-admin"]])

if failCount:
    print("⛔ RIG PORTAL DEPLOY CHECK FAILED: %d of %d" % (failCount, passCount + failCount), file=sys.stderr)
    sys.exit(1)
print("RIG_PORTAL_DEPLOY: OK (%d checks, offline)" % passCount)
