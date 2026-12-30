## AgentsRigPortalPlaceCheck.py <package> <scratch folder> -- the cases of AgentsRigPortalPlaceCheck.test.sh, which makes the machine and the environment.
import json
import os
import subprocess
import sys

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


def runTool(commandName, argumentData):
    runResult = subprocess.run(["bash", os.path.join(rigPackage, "sh-lib/rig/AgentsRigPortalTool.sh"), commandName], input=json.dumps({"person": {"account": "ivy", "tier": "tier-admin"}, "role": "", "arguments": argumentData}), capture_output=True, text=True)
    if runResult.returncode:
        return runResult.returncode, runResult.stderr.strip().split("\n")[-1]
    return json.loads(runResult.stdout)


def readPlace(placeName):
    placeFrame = runTool("place-read", {"name": placeName})
    return placeFrame["arguments"] if isinstance(placeFrame, dict) and placeFrame["command"] == "place-facts" else {"refused": placeFrame}


wsPath = os.path.join(rigFolder, "ws-here")
hereEntry = {"name": "ws-here", "label": "Ws Here", "kind": "workspace", "ceiling": "read-write", "path": wsPath, "state": "present", "isHere": True, "sessions": 1}
farEntry = {"name": "ws-far", "label": "Ws Far", "kind": "workspace", "ceiling": "read-write", "path": os.path.join(rigFolder, "ws-far"), "state": "present", "isHere": False, "sessions": 0}
docsEntry = {"name": "docs", "label": "Docs", "kind": "directory", "ceiling": "read-only", "path": os.path.join(rigFolder, "docs"), "state": "present", "isHere": False, "sessions": None}
goneEntry = {"name": "gone", "label": "Gone", "kind": "directory", "ceiling": "read-write", "path": os.path.join(rigFolder, "gone"), "state": "absent", "isHere": False, "sessions": None}
listFrame = runTool("place-list", {})
listEntries = [entryData for entryData in listFrame["arguments"]["entries"] if not entryData["name"].startswith(".")] if isinstance(listFrame, dict) else listFrame
check("the list names every place, the workspaces first, each with its kind, its path, its state and its sessions", listEntries, [farEntry, hereEntry, docsEntry, goneEntry])
check("and is the frame place-names", listFrame["command"] if isinstance(listFrame, dict) else listFrame, "place-names")

herePlace = readPlace("ws-here")
check("one place has the facts of its row", dict((fieldName, herePlace.get(fieldName)) for fieldName in hereEntry), hereEntry)
check("what the registry holds of it beyond", herePlace.get("facts"), [{"name": "declared-by", "value": "workspace"}, {"name": "workspace", "value": wsPath}, {"name": "registry", "value": os.path.join(wsPath, ".local/agents/directories.registry")}])
check("what stands in it: its consoles and the members whose home it is", herePlace.get("stands"), [{"kind": "console", "name": "DistroSourceConsole.sh", "path": os.path.join(wsPath, "DistroSourceConsole.sh")}, {"kind": "member-home", "name": "keeper-rig", "path": wsPath}])
check("the members that belong to it, each once", [(memberData["name"], memberData["folder"]) for memberData in herePlace.get("members", [])], [("keeper-rig", os.path.join(wsPath, ".local/agents/members/keeper-rig"))])
hereCommands = herePlace.get("commands", [])
check("its commands, each with its package and how it runs, their names in words", (bool(hereCommands), all(commandData["name"] and "_" not in commandData["name"] and commandData["package"].startswith("myx.") and commandData["runs"] in ("output", "terminal") for commandData in hereCommands)), (True, True))
gonePlace = readPlace("gone")
check("a place that is gone is read too, with nothing in it", (gonePlace.get("state"), gonePlace.get("stands"), gonePlace.get("members"), gonePlace.get("commands")), ("absent", [], [], []))
check("a value the registry does not hold is empty: a built-in place stands in no registry", [factData["value"] for factData in readPlace(".skillset-shared").get("facts", []) if factData["name"] != "workspace"], ["built-in", ""])
check("a place there is not, a path and no name are refused", [runTool("place-read", {"name": placeName}) for placeName in ("nowhere", "../ws-here", "")], [(1, "no such place")] * 3)

commandRows = dict((rowText.split("\t")[0], rowText.rstrip("\n").split("\t")[1:]) for rowText in open(os.path.join(rigPackage, "sh-lib/rig/rig-portal-commands.list"), encoding="utf-8") if rowText.startswith("place-"))
check("both are for who administers the rig, and have a feature of their own", commandRows, dict((commandName, ["tool", "tier-admin", "rig", "look", "hub-places"]) for commandName in ("place-list", "place-read")))
check("the feature is declared", [rowText.split("\t")[2:4] for rowText in open(os.path.join(rigPackage, "sh-lib/rig/rig-portal-features.list"), encoding="utf-8") if rowText.startswith("feature\thub-places\t")], [["everyone", "tier-admin"]])

if failCount:
    print("RIG_PORTAL_PLACE: FAILED (%d of %d)" % (failCount, passCount + failCount))
    sys.exit(1)
print("RIG_PORTAL_PLACE: OK (%d cases, offline)" % passCount)
