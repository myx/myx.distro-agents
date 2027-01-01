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


check("the list names each project that has a host, once, with how many it has", runTool("deploy-list", {}), {"command": "deploy-projects", "arguments": {"entries": [{"name": "rigrepo/bb-app", "targets": 2}], "hosts": [{"name": hostName, "projects": ["rigrepo/bb-app"]} for hostName in ("one.example:2222", "two.example:22")]}})
check("with no deploy tooling it says so, and names no project", runTool("deploy-list", {}, sys.argv[3]), {"command": "deploy-projects", "arguments": {"entries": [], "isMissing": True}})

appFrame = runTool("deploy-read", {"name": "rigrepo/bb-app"})
appFacts = appFrame["arguments"] if isinstance(appFrame, dict) else {"refused": appFrame}
check("one project is the frame deploy-facts, by its name", (isinstance(appFrame, dict) and appFrame["command"], appFacts.get("name")), ("deploy-facts", "rigrepo/bb-app"))
check("its hosts", appFacts.get("hosts"), [{"target": "one.example:2222"}, {"target": "two.example:22"}])
check("what it uploads, and where to", appFacts.get("folders"), [{"folder": "data/web", "place": "/usr/local/www", "by": "rigrepo/bb-app"}])
check("its install steps in the order they run, each with the project it is from", appFacts.get("steps"), [{"script": "host/install/base.1.txt", "by": "rigrepo/aa-base"}, {"script": "host/install/app.1.txt", "by": "rigrepo/bb-app"}, {"script": "host/install/app.9.txt", "by": "rigrepo/bb-app"}])
check("a setting by its name alone", appFacts.get("settings"), [{"name": "RIG_PASS", "does": "create", "by": "rigrepo/aa-base", "isFree": True}])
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

check("a project with nothing to deploy has every group, each empty", runTool("deploy-read", {"name": "rigrepo/cc-plain"}), {"command": "deploy-facts", "arguments": {"name": "rigrepo/cc-plain", "plan": "", "compare": "", "commit": "", "hosts": [], "folders": [], "steps": [], "settings": [], "scripts": [], "runs": [], "keys": [], "requires": [], "changes": [], "files": [], "uningested": [], "uncommitted": [], "faults": []}})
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
check("a project inside a larger checkout is not offered for a sync, and is refused one", ("isCheckout" in changedFacts, runTool("deploy-sync", {"name": "rigrepo/bb-app", "uncommitted": "added lamp.txt"})), (False, (1, "its source is in no git checkout that can be read here")))
listEntry = runTool("deploy-list", {})["arguments"]["entries"][0]
check("and the list names it as the last one", (0 <= time.time() - listEntry.get("last", {}).pop("at", 0) < 600, listEntry), (True, {"name": "rigrepo/bb-app", "targets": 2, "last": startedRun}))
with open(sys.argv[2], encoding="utf-8") as callFile:
    callText = callFile.read()
check("each host was called once for the deploy, and once after it with nothing to run there", [[(hostName in callLine, callLine.endswith(" true")) for callLine in callText.splitlines()].count((True, isCheck)) for hostName in ("one.example", "two.example") for isCheck in (False, True)], [1] * 4)

checkFrames = [runTool("deploy-host-check", {"name": hostName}) for hostName in hostNames]
check("a host that answers is reached, and one that does not is unknown, each with the moment", [(checkFrame["command"], checkFrame["arguments"]["state"], 0 <= time.time() - checkFrame["arguments"]["at"] < 600) if isinstance(checkFrame, dict) else checkFrame for checkFrame in checkFrames], [("deploy-host", "reached", True), ("deploy-host", "unknown", True)])
with open(sys.argv[2], encoding="utf-8") as callFile:
    checkCalls = callFile.read()[len(callText):]
check("each is asked once, and runs nothing there", [(hostName in callLine, callLine.endswith(" true")) for hostName, callLine in zip(("one.example", "two.example"), checkCalls.splitlines())], [(True, True)] * 2)
check("a host that no project names is refused, and is not asked", ([runTool("deploy-host-check", {"name": hostName}) for hostName in ("one.example", "other.example:22", "")], open(sys.argv[2], encoding="utf-8").read()[len(callText):] == checkCalls), ([(1, "no such host")] * 3, True))

hostRows = runTool("deploy-list", {})["arguments"].get("hosts", [])
check("the list names each host with its projects, and what its last check gave", [(hostRow["name"], "rigrepo/bb-app" in hostRow["projects"], hostRow.get("state"), hostRow.get("at", 0) > 0, hostRow.get("reached", 0) > 0) for hostRow in hostRows if hostRow["name"] in hostNames], [(hostNames[0], True, "reached", True, True), (hostNames[1], True, "unknown", True, False)])

buildFrame = runTool("build-start", {"way": "ingest"})
buildTask = buildFrame["arguments"].get("task", "") if isinstance(buildFrame, dict) else ""
check("the start of an ingest is the frame build-task, and names its task alone", (isinstance(buildFrame, dict) and buildFrame["command"], list(buildFrame["arguments"]) if isinstance(buildFrame, dict) else buildFrame, buildTask.startswith("action-")), ("build-task", ["task"], True))
taskData = readEnded(buildTask)
check("it is done on the line build, and its record names the person who asked, the way and the Hub", [taskData.get(factName) for factName in ("line", "state", "by", "action", "trigger")], ["build", "done", "ivy", "build-ingest", "hub"])
taskCount = len(runRunner("--task-list"))
check("a way there is not is refused, and so is a workspace that cannot build", [runTool("build-start", {"way": "all"}), runTool("build-start", {}), runTool("build-start", {"way": "index"}, sys.argv[4])], [(1, "no such way to build")] * 2 + [(1, "not installed beside this package: myx.distro-source, which builds")])
subprocess.run([sys.executable, "-B", os.path.join(rigPackage, "../myx.distro-source/sh-lib/runner/SourceRunner.py"), "--task-put", "deploy", "--", "/bin/sleep", "20"], capture_output=True, check=True)
check("nor does one start while a deploy is under way", (runTool("build-start", {"way": "ingest"}), len(runRunner("--task-list")) - taskCount), ((1, "a deploy is under way, and it sends what is built: ask again when the line deploy is empty"), 1))


def runGit(gitFolder, *gitWords):
    subprocess.run(["git", "-C", gitFolder, "-c", "user.name=rig", "-c", "user.email=rig@example.org"] + list(gitWords), check=True, capture_output=True)


def writeText(filePath, fileText):
    with open(filePath, "w", encoding="utf-8") as textFile:
        textFile.write(fileText)


## its own checkout, whose origin is one commit ahead
appFolder = os.path.join(os.environ["MMDAPP"], "source/rigrepo/bb-app")
originFolder, otherFolder = (os.path.join(os.path.dirname(os.environ["MMDAPP"]), folderName) for folderName in ("origin.git", "other"))
subprocess.run(["git", "init", "-q", "--bare", originFolder], check=True)
os.remove(os.path.join(appFolder, "lamp.txt"))
for gitWords in (("init", "-q", "-b", "main"), ("add", "-A"), ("commit", "-q", "-m", "rig"), ("remote", "add", "origin", originFolder), ("push", "-q", "-u", "origin", "main")):
    runGit(appFolder, *gitWords)
subprocess.run(["git", "clone", "-q", "-b", "main", originFolder, otherFolder], check=True, capture_output=True)
writeText(os.path.join(otherFolder, "newer.txt"), "from the origin\n")
for gitWords in (("add", "-A"), ("commit", "-q", "-m", "newer"), ("push", "-q", "origin", "main")):
    runGit(otherFolder, *gitWords)
writeText(os.path.join(appFolder, "own.txt"), "mine\n")
syncFacts = runTool("deploy-read", {"name": "rigrepo/bb-app"})["arguments"]
check("a project that is its own checkout says so, with what is not committed", (syncFacts.get("isCheckout"), syncFacts.get("uncommitted")), (True, [{"change": "added", "path": "own.txt"}]))
check("a sync is refused where other work is uncommitted than the person was shown", [runTool("deploy-sync", {"name": "rigrepo/bb-app", "uncommitted": shownText}) for shownText in ("", "added other.txt")], [(1, "what is not committed in rigrepo/bb-app is not what was shown, read it again")] * 2)
check("so is one of a project there is not, by a path or by no name", [runTool("deploy-sync", {"name": projectName, "uncommitted": ""}) for projectName in ("rigrepo/none", "../ws/source/rigrepo/bb-app", "")], [(1, "no such project")] * 3)
check("and none of them pulled anything", os.path.exists(os.path.join(appFolder, "newer.txt")), False)
check("the sync of what was shown is the frame deploy-synced", runTool("deploy-sync", {"name": "rigrepo/bb-app", "uncommitted": "added own.txt"}), {"command": "deploy-synced", "arguments": {}})
check("it brings the newer source, and keeps a file the origin does not have", [os.path.exists(os.path.join(appFolder, fileName)) for fileName in ("newer.txt", "own.txt")], [True, True])
check("which then stands among the files not taken in yet", {"file": "newer.txt"} in runTool("deploy-read", {"name": "rigrepo/bb-app"})["arguments"].get("uningested", []), True)
runGit(appFolder, "remote", "set-url", "origin", originFolder + ".gone")
check("a sync the repository does not answer says that it did not complete", runTool("deploy-sync", {"name": "rigrepo/bb-app", "uncommitted": "added own.txt"}), (1, "the sync of rigrepo/bb-app did not complete"))

settingFacts = runTool("deploy-read", {"name": "rigrepo/bb-app"})["arguments"]
settingAsked = {"name": "rigrepo/bb-app", "setting": "RIG_PASS", "value": "typed-never-shown", "file": settingFacts.get("settingFile")}
check("a setting is refused for a project there is not, by a path or by no name", [runTool("deploy-setting-set", dict(settingAsked, name=projectName)) for projectName in ("rigrepo/none", "../ws/source/rigrepo/bb-app", "")], [(1, "no such project")] * 3)
check("one that the project does not have is refused with its reason", runTool("deploy-setting-set", dict(settingAsked, setting="RIG_NONE")), (1, "rigrepo/bb-app has no setting RIG_NONE"))
check("so is one for another file than the person was shown", runTool("deploy-setting-set", dict(settingAsked, file="1-1")), (1, "the project.inf of rigrepo/bb-app is not the one that was shown, read it again"))
check("a refused value is not repeated", "two words" in str(runTool("deploy-setting-set", dict(settingAsked, value="two words"))), False)
check("a value that holds a line break is refused, and never cut", runTool("deploy-setting-set", dict(settingAsked, value="one\ntwo"))[0:1], (1,))
check("a setting takes the value, as the frame deploy-setting-changed", runTool("deploy-setting-set", settingAsked), {"command": "deploy-setting-changed", "arguments": {}})
check("which stands in the file of that project alone", ["RIG_PASS:define:typed-never-shown" in open(os.path.join(os.environ["MMDAPP"], "source/rigrepo", projectName, "project.inf"), encoding="utf-8").read() for projectName in ("bb-app", "aa-base")], [True, False])
check("the next read has the file as not taken in yet, and shows no value", (lambda nextFacts: ({"file": "project.inf"} in nextFacts["uningested"], nextFacts["settingFile"] != settingFacts["settingFile"], "never-shown" in json.dumps(nextFacts)))(runTool("deploy-read", {"name": "rigrepo/bb-app"})["arguments"]), (True, True, False))
logTexts = [open(os.path.join(folderPath, fileName), encoding="utf-8", errors="replace").read() for folderPath, _, fileNames in os.walk(os.path.join(os.environ["MMDAPP"], ".local/parts")) for fileName in fileNames]
check("the log says who changed which setting, and no value", (any("deploy-setting-set" in logText and "ivy" in logText and "RIG_PASS" in logText for logText in logTexts), any("typed-never-shown" in logText for logText in logTexts)), (True, False))

commandRows = dict((rowText.split("\t")[0], rowText.rstrip("\n").split("\t")[1:]) for rowText in open(os.path.join(rigPackage, "sh-lib/rig/rig-portal-commands.list"), encoding="utf-8") if rowText.startswith(("deploy-", "build-")))
check("all are for who administers the rig, a setting for the owner, and have a feature of their own, and only an own window starts one", commandRows, dict((commandName, ["tool", "tier-owner" if commandName == "deploy-setting-set" else "tier-admin", "rig", windowKind, "hub-deploy"]) for commandName, windowKind in (("deploy-setting-set", "own"), ("deploy-list", "look"), ("deploy-read", "look"), ("deploy-start", "own"), ("deploy-host-check", "own"), ("deploy-sync", "own"), ("build-start", "own"))))
check("the feature is declared", [rowText.split("\t")[2:4] for rowText in open(os.path.join(rigPackage, "sh-lib/rig/rig-portal-features.list"), encoding="utf-8") if rowText.startswith("feature\thub-deploy\t")], [["everyone", "tier-admin"]])

if failCount:
    print("⛔ RIG PORTAL DEPLOY CHECK FAILED: %d of %d" % (failCount, passCount + failCount), file=sys.stderr)
    sys.exit(1)
print("RIG_PORTAL_DEPLOY: OK (%d checks, offline)" % passCount)
