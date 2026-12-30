## AgentsRigPortalManualCheck.py <package> -- the cases of AgentsRigPortalManualCheck.test.sh, which makes the workspace and the environment.
import json
import os
import subprocess
import sys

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


def runTool(commandName, argumentData):
    runResult = subprocess.run(["bash", os.path.join(rigPackage, "sh-lib/rig/AgentsRigPortalTool.sh"), commandName], input=json.dumps({"person": {"account": "ivy", "tier": "tier-admin"}, "role": "", "arguments": argumentData}), capture_output=True, text=True)
    if runResult.returncode:
        return runResult.returncode, runResult.stderr.strip().split("\n")[-1]
    return json.loads(runResult.stdout)


appEntry = {"name": "rigrepo/aa-app", "title": ""}
baseEntry = {"name": "rigrepo/zz-base", "title": "The \"base\" \\ of all"}
check("the user manuals are listed with their first heading, and a project without one is left out", runTool("manual-list", {"kind": "user"}), {"command": "manual-names", "arguments": {"kind": "user", "entries": [appEntry, baseEntry, {"name": "rigrepo/zz-last", "title": ""}]}})
check("the maintainer manuals are a list of their own", runTool("manual-list", {"kind": "maintainer"}), {"command": "manual-names", "arguments": {"kind": "maintainer", "entries": [{"name": "rigrepo/aa-app", "title": "aa magic"}]}})
check("a manual is read as it is", runTool("manual-read", {"kind": "user", "name": "rigrepo/zz-base"}), {"command": "manual-text", "arguments": {"kind": "user", "name": "rigrepo/zz-base", "text": "A badge line.\n\n# The \"base\" \\ of all  \n\nIts text.\n\n# Another heading"}})
check("and the other kind of the same project is another text", runTool("manual-read", {"kind": "maintainer", "name": "rigrepo/aa-app"}), {"command": "manual-text", "arguments": {"kind": "maintainer", "name": "rigrepo/aa-app", "text": "# aa magic\n\nMaintainer notes."}})
check("a kind there is not is refused by both", [runTool("manual-list", {"kind": "secret"}), runTool("manual-list", {}), runTool("manual-read", {"kind": "secret", "name": "rigrepo/aa-app"})], [(1, "no such kind of manual")] * 3)
check("a project there is not, one with no manual of the kind, a path and no name are refused", [runTool("manual-read", {"kind": "maintainer", "name": projectName}) for projectName in ("rigrepo/none", "rigrepo/zz-base", "../ws/source/rigrepo/aa-app", "")], [(1, "no such manual")] * 4)

commandRows = dict((rowText.split("\t")[0], rowText.rstrip("\n").split("\t")[1:]) for rowText in open(os.path.join(rigPackage, "sh-lib/rig/rig-portal-commands.list"), encoding="utf-8") if rowText.startswith("manual-"))
check("both are for who administers the rig, as the help of the tooling is", commandRows, dict((commandName, ["tool", "tier-admin", "rig", "look", "hub-actions"]) for commandName in ("manual-list", "manual-read")))

if failCount:
    print("RIG_PORTAL_MANUAL: FAILED (%d of %d)" % (failCount, passCount + failCount))
    sys.exit(1)
print("RIG_PORTAL_MANUAL: OK (%d cases, offline)" % passCount)
