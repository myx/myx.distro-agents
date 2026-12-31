## AgentsRigPortalDashboardCheck.py <package> <scratch folder> -- the cases of AgentsRigPortalDashboardCheck.test.sh, which makes the machine and the environment.
import datetime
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


def listRows(listName, rowStart):
    with open(os.path.join(rigPackage, listName), encoding="utf-8") as listFile:
        return [rowText.rstrip("\n").split("\t") for rowText in listFile if rowText.startswith(rowStart)]


def readPanels(viewerTier):
    runResult = subprocess.run(["bash", os.path.join(rigPackage, "sh-lib/rig/AgentsRigPortalTool.sh"), "dashboard-read"], input=json.dumps({"person": {"account": "ivy", "tier": viewerTier}, "role": "", "arguments": {}}), capture_output=True, text=True)
    if runResult.returncode:
        return {}, "%s %s" % (runResult.returncode, runResult.stderr.strip())
    panelFrame = json.loads(runResult.stdout)
    return dict((panelData["name"], panelData) for panelData in panelFrame["arguments"]["panels"]) if panelFrame["command"] == "dashboard-panels" else {}, runResult.stdout


adminPanels, adminText = readPanels("tier-admin")
ownerPanels, ownerText = readPanels("tier-owner")
check("an admin gets the panels of the work and of the machine", [panelName for panelName in adminPanels if panelName != "team"], ["sessions", "pending", "machine", "disk", "testing"])
check("the owner gets the team data as well", [panelName for panelName in ownerPanels if panelName not in adminPanels], ["team-data"])
check("nothing an admin gets names a folder of the machine", (bool(adminPanels), rigFolder in adminText), (True, False))
check("a lower tier gets none, and neither does one that is no tier", [readPanels(viewerTier) for viewerTier in ("tier-client", "tier-contact", "tier-moot", "tier-none", "")], [({}, '{"command":"dashboard-panels","arguments":{"panels":[]}}\n')] * 5)

sessionPanel = adminPanels.get("sessions", {})
sessionFigures = dict((figureData["name"], figureData) for figureData in sessionPanel.get("figures", []))
check("a panel has its label in words", sessionPanel.get("label"), "Sessions And Agents")
check("a figure has its label, its value, its unit and its level, and no share where it is no part of a whole", sessionFigures.get("sessions-unclosed"), {"name": "sessions-unclosed", "label": "Sessions Unclosed", "value": "0", "unit": "count", "level": "ok", "share": None, "limit": None, "warnFrom": None, "badFrom": None})
diskFigures = [figureData for figureData in adminPanels.get("disk", {}).get("figures", []) if figureData["name"] == "workspace-used"]
check("a part of a whole has its share as a number", [(figureData["unit"], type(figureData["share"]).__name__, 0 <= figureData["share"] <= 100) for figureData in diskFigures], [("bytes", "int", True)])
check("what has a limit comes with it and with where its two levels begin, as numbers in the unit of its value", [0 < figureData.get("warnFrom", 0) < figureData.get("badFrom", 0) < figureData.get("limit", 0) >= int(figureData["value"]) for figureData in diskFigures], [True])
check("a panel with nothing to count yet comes with its words", (adminPanels.get("pending", {}).get("figures"), adminPanels.get("pending", {}).get("words", "")[:41]), ([], "Nobody has asked anything here yet. A que"))
check("a figure that is a text keeps its path whole", [figureData["value"] for figureData in ownerPanels.get("team-data", {}).get("figures", []) if figureData["name"] == "root"], [os.path.join(rigFolder, "ws-here/.local/agents/team-data-root")])

def addRun(runName, runMember, runDay, tokensRead):
    agentsFolder = os.path.join(rigFolder, "ws-here/.local/agents")
    os.makedirs(os.path.join(agentsFolder, "spawned", runName))
    os.makedirs(os.path.join(agentsFolder, "sessions", runName))
    with open(os.path.join(agentsFolder, "spawned", runName, runName + ".spawn.md"), "w", encoding="utf-8") as recordFile:
        recordFile.write("---\nsession-id: %s\nspawn-id: %s\nstart-context: spawned\nworkspace: ws-here\nexecuting-workspace: ws-here\npaying-workspace: ws-here\nowner: %s\nstatus: spawn-succeeded\nstarted-at: %s 09:00 +0000\nresolved-at: %s 09:30 +0000\nexit-code: 0\n---\n\n# Spawn session: %s\n" % (runName, runName, runMember, runDay, runDay, runName))
    with open(os.path.join(agentsFolder, "sessions", runName, "tokens"), "w", encoding="utf-8") as tokensFile:
        tokensFile.write("0 %d 3 2\n" % tokensRead)


def dayBack(dayCount, lastDay=None):
    return ((lastDay or datetime.date.today()) - datetime.timedelta(days=dayCount)).isoformat()


check("with no tokens counted there is no chart of them", "token-trend" in ownerPanels, False)
for memberAt, memberName in enumerate("keeper-" + memberLetter for memberLetter in "abcdefghijk"):
    addRun("run-" + memberName, memberName, dayBack(2), 100 * (memberAt + 1))
addRun("run-late", "keeper-a", dayBack(0), 7)
chartPanel = readPanels("tier-owner")[0].get("token-trend", {})
chartData = chartPanel.get("chart", {})
check("the owner gets the tokens by day and member as a panel with a chart and no figures", (chartPanel.get("label"), chartPanel.get("figures"), chartPanel.get("words")), ("Tokens By Day And Member", [], ""))
check("an admin gets no chart of the tokens", "token-trend" in readPanels("tier-admin")[0], False)
check("the chart says that its figures add up, that a bucket is a day and that today is not over", (chartData.get("measure"), chartData.get("eachLasts"), chartData.get("isLastUnfinished")), ({"kind": "number", "addsUp": "always"}, "day", True))
check("its days begin with the first one counted, and a day with no run is there", chartData.get("moments"), [dayBack(2), dayBack(1), dayBack(0)])
check("the nine members with the most tokens are named, the greatest first, each with its tokens of every kind", chartData.get("sources"), [{"id": "keeper-" + memberLetter, "name": "keeper-" + memberLetter, "values": [100 * ("abcdefghijk".index(memberLetter) + 1) + 5, 0, 0]} for memberLetter in "kjihgfedc"])
check("the others come as one sum a day, with their number", chartData.get("leftOut"), {"sources": {"count": 2, "values": [310, 0, 12]}})
addRun("run-old", "keeper-a", dayBack(40), 100000)
chartData = readPanels("tier-owner")[0].get("token-trend", {}).get("chart", {})
check("it goes back thirty days, today among them, and what is older is not counted", (len(chartData.get("moments", [])), chartData.get("moments", [""])[0], chartData.get("leftOut", {}).get("sources", {}).get("count")), (30, dayBack(29), 2))

statsFolder = os.path.join(rigFolder, "ws-here/.local/agents/stats")
os.rename(statsFolder, statsFolder + ".aside")
with open(statsFolder, "w", encoding="utf-8"):
    faultPanels = readPanels("tier-owner")[0]
os.remove(statsFolder)
os.rename(statsFolder + ".aside", statsFolder)
check("statistics that cannot be read are said in the panel, and the other panels still come", (faultPanels.get("token-trend"), "machine" in faultPanels), ({"name": "token-trend", "label": "Tokens By Day And Member", "figures": [], "words": "The statistics of the runs could not be read."}, True))

trendProgram = os.path.join(rigPackage, "sh-lib/schedule/AgentsDispatcherStatsTokenTrend.awk")
for lastDay in (datetime.date(2026, 3, 2), datetime.date(2028, 3, 1), datetime.date(2027, 1, 5), datetime.date(2026, 12, 31)):
    trendRows = "2020-01-01\tkeeper-a\t-\t-\t-\t1\t1\t0\t0\t0\n%s\tkeeper-a\t-\t-\t-\t1\t0\t2999999990\t7\t3\n-\tkeeper-b\t-\t-\t-\t1\t9\t0\t0\t0\n" % lastDay.isoformat()
    trendResult = subprocess.run(["awk", "-v", "wantToday=" + lastDay.isoformat(), "-f", trendProgram], input=trendRows, capture_output=True, text=True)
    trendFields = [rowText.split("\t") for rowText in trendResult.stdout.splitlines()]
    check("the thirty days before and with %s" % lastDay.isoformat(), [rowFields[1] for rowFields in trendFields if rowFields[0] == "chart-moment"], [dayBack(dayCount, lastDay) for dayCount in range(29, -1, -1)])
    check("a great sum is whole, and a run with no day is not counted, on %s" % lastDay.isoformat(), [rowFields[1:2] + rowFields[-1:] for rowFields in trendFields if rowFields[0] in ("chart-source", "chart-rest")], [["keeper-a", "3000000000"]])

consolePanels = set(tuple(rowFields[1:3]) for rowFields in listRows("sh-lib/config/dashboard-panels.list", "panel\t"))
hubPanels = set(tuple(rowFields[1:3]) for rowFields in listRows("sh-lib/rig/rig-portal-panels.list", "panel\t")) if os.path.exists(os.path.join(rigPackage, "sh-lib/rig/rig-portal-panels.list")) else set()
check("every panel the Hub sends is one of the console", sorted(hubPanels - consolePanels), [])
check("what the console has beyond is the state of git, and the shorter panel of the tokens", sorted(consolePanels - hubPanels), [("root", "team-data-git"), ("root", "tokens")])
check("the command is for who administers the rig, and has a feature of its own", listRows("sh-lib/rig/rig-portal-commands.list", "dashboard-read\t"), [["dashboard-read", "tool", "tier-admin", "rig", "look", "hub-dashboard"]])
check("the feature is declared", [rowFields[2:4] for rowFields in listRows("sh-lib/rig/rig-portal-features.list", "feature\thub-dashboard\t")], [["everyone", "tier-admin"]])

if failCount:
    print("RIG_PORTAL_DASHBOARD: FAILED (%d of %d)" % (failCount, passCount + failCount))
    sys.exit(1)
print("RIG_PORTAL_DASHBOARD: OK (%d cases, offline)" % passCount)
