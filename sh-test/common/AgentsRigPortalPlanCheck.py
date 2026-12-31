## AgentsRigPortalPlanCheck.py <package> -- the cases of AgentsRigPortalPlanCheck.test.sh, which makes the workspace and the environment.
import json
import os
import subprocess
import sys

rigPackage, emptyData = sys.argv[1:]
passCount = failCount = 0


def check(caseName, gotValue, wantValue):
    global passCount, failCount
    if gotValue == wantValue:
        passCount += 1
        print("  PASS  %s" % caseName)
    else:
        failCount += 1
        print("  FAIL  %s\n        got:  %r\n        want: %r" % (caseName, gotValue, wantValue))


def runTool(commandName, argumentData, **ownNames):
    runResult = subprocess.run(["bash", os.path.join(rigPackage, "sh-lib/rig/AgentsRigPortalTool.sh"), commandName], input=json.dumps({"person": {"account": "ivy", "tier": "tier-admin"}, "role": "", "arguments": argumentData}), capture_output=True, text=True, env={**os.environ, **ownNames})
    if runResult.returncode:
        return runResult.returncode, runResult.stderr.strip().split("\n")[-1]
    return json.loads(runResult.stdout)


rigEpic = {"name": "epic-blueprint-20261102T0000Z-rig.md", "title": "The \"rig\" \\ epic", "kind": "epic", "state": "running", "done": 1, "total": 3, "points": ["S1 - First feature (2 open)"]}
oldEpic = {"name": "epic-blueprint-20261103T0000Z-rig-old.md", "title": "The old epic", "kind": "epic", "state": "closed", "done": 1, "total": 1, "points": []}
rigPlan = {"name": "planning-20261103T0000Z-rig-plan.md", "title": "The rig planning", "kind": "plan", "state": "unknown", "done": 1, "total": 2, "points": ["Q1. First open question? Interview."]}
def plainRow(planName, planTitle, planKind, planState="unknown"):
    return {"name": planName, "title": planTitle, "kind": planKind, "state": planState, "done": 0, "total": 0, "points": []}


fileRows = [plainRow("rig-lamps.backlog.md", "Backlog of the lamps", "backlog"), plainRow("20261101-hall.sketch.md", "Sketch of the hall", "sketch")]
goalRow = plainRow("note-20261106T0000Z-daily-state-and-lock.md", "The goals of the day", "goal")
proposalRows = [plainRow("proposal-20261104T0000Z-rig-lamps.md", "Proposal: more lamps", "proposal", "closed"), plainRow("proposal-20261105T0000Z-rig-yard.md", "Proposal: a yard", "proposal")]
check("the epics and the plans are listed with their title, their state, how much is done and what is open, and no other document is", runTool("plan-list", {}), {"command": "plan-names", "arguments": {"entries": [rigEpic, oldEpic, rigPlan] + proposalRows + fileRows + [goalRow]}})
check("a team with no plan yet has the files of its workspace alone", runTool("plan-list", {}, MDAT_DATA_ROOT=emptyData), {"command": "plan-names", "arguments": {"entries": fileRows}})
check("one is read as it is, without the fields at its head", runTool("plan-read", {"name": oldEpic["name"]}), {"command": "plan-text", "arguments": {"name": oldEpic["name"], "text": "# The old epic\n\n## Done\n\n- S1.1: the first outcome holds."}})
check("a plan is read too", runTool("plan-read", {"name": rigPlan["name"]})["arguments"]["text"].split("\n")[0], "# The rig planning")
for readRow, readText in ((proposalRows[0], "# Proposal: more lamps\n\nOne lamp more."), (fileRows[0], "# Backlog of the lamps\n\n- A lamp for the attic."), (fileRows[1], "# Sketch of the hall"), (goalRow, "# The goals of the day\n\n- Light the hall.")):
    check("a document of the kind %s is read" % readRow["kind"], runTool("plan-read", {"name": readRow["name"]}), {"command": "plan-text", "arguments": {"name": readRow["name"], "text": readText}})
check("another document of the team, a name there is not, a path and no name are refused", [runTool("plan-read", {"name": wantedName}) for wantedName in ("note-20261103T0000Z-rig-secret.md", "note-20261106T0000Z-other-state-and-lock.md", "team.spec.md", "none.backlog.md", "../backlog/rig-lamps.backlog.md", "note-20261107T0000Z-daily-state-and-lock.md", "proposal-20261107T0000Z-none.md", "epic-blueprint-20261104T0000Z-none.md", "planning-../../planning-20261103T0000Z-rig-plan.md", "")], [(1, "no such plan")] * 10)

commandRows = dict((rowText.split("\t")[0], rowText.rstrip("\n").split("\t")[1:]) for rowText in open(os.path.join(rigPackage, "sh-lib/rig/rig-portal-commands.list"), encoding="utf-8") if rowText.startswith("plan-"))
check("both are for who administers the rig", commandRows, dict((commandName, ["tool", "tier-admin", "rig", "look", "hub-plans"]) for commandName in ("plan-list", "plan-read")))

if failCount:
    print("RIG_PORTAL_PLAN: FAILED (%d of %d)" % (failCount, passCount + failCount))
    sys.exit(1)
print("RIG_PORTAL_PLAN: OK (%d cases, offline)" % passCount)
