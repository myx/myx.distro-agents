## AgentsRigPortalHelpCheck.py <package> <scratch folder> -- the cases of AgentsRigPortalHelpCheck.test.sh, which makes the workspace and the environment.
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


def foundNames(queryText):
    foundFrame = runTool("help-search", {"query": queryText})
    return [entryData["name"] for entryData in foundFrame["arguments"]["entries"]] if isinstance(foundFrame, dict) else foundFrame


quokkaEntry = {"name": "QuokkaFeed.fn.sh", "project": "rig/farm", "summary": "Feeds every \"marsupial\" of a host.", "isNamed": True}
wombatEntry = {"name": "WombatCount.fn.sh", "project": "rig/farm", "summary": "Counts what a QuokkaFeed left \\ over.", "isNamed": False}
check("a command is found by its name, before the one whose help speaks of it", runTool("help-search", {"query": "quokkafeed"}), {"command": "help-found", "arguments": {"query": "quokkafeed", "entries": [quokkaEntry, wombatEntry], "more": False}})
check("by a word of its help, and by one of its syntax", (foundNames("MARSUPIAL"), foundNames("wallaby")), (["QuokkaFeed.fn.sh"], ["QuokkaFeed.fn.sh"]))
check("only what holds every word is found, in the name or the help", (foundNames("quokka marsupial"), foundNames("quokka numbat")), (["QuokkaFeed.fn.sh"], []))
check("a word is text and no pattern", (foundNames("marsup.al"), foundNames("quokkafeed left \\ over")), ([], ["WombatCount.fn.sh"]))
check("spaces around the words count for nothing, and spaces alone are no search", (foundNames("  quokka   marsupial "), foundNames("   ")), (["QuokkaFeed.fn.sh"], (1, "the search takes 2 to 200 characters")))
check("a command whose file is gone is found by its name", runTool("help-search", {"query": "numbat"})["arguments"]["entries"] if isinstance(runTool("help-search", {"query": "numbat"}), dict) else None, [{"name": "NumbatGone.fn.sh", "project": "", "summary": "", "isNamed": True}])
bilbyFrame = runTool("help-search", {"query": "bilbystep"})
check("a long answer is cut, and says so", (len(bilbyFrame["arguments"]["entries"]), bilbyFrame["arguments"]["more"]) if isinstance(bilbyFrame, dict) else bilbyFrame, (50, True))
localEntry = [entryData for entryData in runTool("help-search", {"query": "distrolocaltools"})["arguments"]["entries"] if entryData["isNamed"]] if isinstance(bilbyFrame, dict) else []
check("a command of the family names its package", [(entryData["name"], entryData["project"]) for entryData in localEntry], [("DistroLocalTools.fn.sh", "myx/myx.distro-.local")])
check("a search of one letter, of two lines and of too many letters is refused", [runTool("help-search", {"query": queryText}) for queryText in ("a", "ab\ncd", "a" * 201)], [(1, "the search takes 2 to 200 characters"), (1, "the search is one line"), (1, "the search takes 2 to 200 characters")])

check("the help of a command is read, its syntax first", runTool("help-read", {"name": "QuokkaFeed.fn.sh"}), {"command": "help-text", "arguments": {"name": "QuokkaFeed.fn.sh", "text": "📘 syntax: QuokkaFeed.fn.sh <host> --wallaby-only\n##  Summary:\n\n\t\tFeeds every \"marsupial\" of a host.\n\n##  Examples:\n\n\t\tQuokkaFeed.fn.sh farm-a"}})
check("a command with no help answers an empty text", runTool("help-read", {"name": "NumbatGone.fn.sh"}), {"command": "help-text", "arguments": {"name": "NumbatGone.fn.sh", "text": ""}})
check("a command there is not, a path and no name are refused", [runTool("help-read", {"name": commandName}) for commandName in ("DingoNone.fn.sh", "../QuokkaFeed.fn.sh", "")], [(1, "no such command")] * 3)
check("no command was run", os.path.exists(os.path.join(rigFolder, "ran")), False)

commandRows = dict((rowText.split("\t")[0], rowText.rstrip("\n").split("\t")[1:]) for rowText in open(os.path.join(rigPackage, "sh-lib/rig/rig-portal-commands.list"), encoding="utf-8") if rowText.startswith("help-"))
check("both are for who administers the rig, with the feature of the operations", commandRows, dict((commandName, ["tool", "tier-admin", "rig", "look", "hub-actions"]) for commandName in ("help-search", "help-read")))

if failCount:
    print("RIG_PORTAL_HELP: FAILED (%d of %d)" % (failCount, passCount + failCount))
    sys.exit(1)
print("RIG_PORTAL_HELP: OK (%d cases, offline)" % passCount)
