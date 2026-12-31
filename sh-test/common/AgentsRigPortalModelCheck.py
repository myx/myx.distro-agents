#!/usr/bin/env python3
## AgentsRigPortalModelCheck.py <package> <scratch folder> -- the cases of AgentsRigPortalModelCheck.test.sh, which makes the scratch rig. One line a case, and exit 1 with any failed.

import json
import os
import subprocess
import sys

packageRoot, scratchFolder = sys.argv[1:3]
rigFolder = os.path.join(packageRoot, "sh-lib/rig")
sys.path.insert(0, rigFolder)
import AgentsRigPortalApi

caseCounts = {"PASS": 0, "FAIL": 0}


def check(caseText, gotValue, wantValue):
    caseWord = "PASS" if gotValue == wantValue else "FAIL"
    caseCounts[caseWord] += 1
    print("  %s  %s" % (caseWord, caseText) + ("" if caseWord == "PASS" else "\n        got:  %r\n        want: %r" % (gotValue, wantValue)), flush=True)


def runTool(commandName, tierName, argumentData, roleName=""):
    ## the frame, or the exit status and the reason of a refusal
    runResult = subprocess.run(["bash", os.path.join(rigFolder, "AgentsRigPortalTool.sh"), commandName], input=json.dumps({"person": {"tier": tierName}, "role": roleName, "arguments": argumentData}), capture_output=True, text=True)
    return json.loads(runResult.stdout) if runResult.returncode == 0 else (runResult.returncode, runResult.stderr.strip().splitlines()[-1])


def askId(fileName):
    with open(os.path.join(scratchFolder, fileName), encoding="utf-8") as idFile:
        return idFile.readline().strip()


portalApi = AgentsRigPortalApi.PortalApi([os.path.join(rigFolder, "rig-portal-commands.list")], os.path.join(scratchFolder, "state"), os.path.join(rigFolder, "AgentsRigPortalModel.sh"), os.path.join(rigFolder, "AgentsRigPortalTool.sh"), {}, "")
portalApi.readModel()
check("the rig is read", portalApi.modelFault, "")
if portalApi.modelFault:
    sys.exit("⛔ ERROR: with no model no case can be judged")


def seen(accountName, tierName):
    personData = {"account": accountName, "tier": tierName}
    return portalApi.visibleModel(personData, portalApi.userData(personData, ""))


def groupsOf(visibleData):
    return sorted(groupData["id"] for groupData in visibleData["groups"])


def sessionsOf(visibleData):
    return sorted({linkData["device"] for linkData in visibleData["links"]})


ACME, PRODUCT, WORKSPACE = "organisation:acme", "product:rmm2", "workspace"
ownerView = seen("boss", "tier-owner")
check("the owner sees every group", groupsOf(ownerView), [ACME, "organisation:other", PRODUCT, WORKSPACE])
check("and every session", sessionsOf(ownerView), ["s-one", "s-two"])
check("a group says its kind and its name", [(groupData["kind"], groupData["name"]) for groupData in ownerView["groups"] if groupData["id"] in (PRODUCT, WORKSPACE)], [("workspace", "ws"), ("product", "Remote manager")])
check("a session stands in the workspace and in its product", sorted(linkData["group"] for linkData in ownerView["links"] if linkData["device"] == "s-one"), [PRODUCT, WORKSPACE])
check("with its name, quotes and backslash whole", {linkData["name"] for linkData in ownerView["links"] if linkData["device"] == "s-one"}, {'Care for the "fleet" \\ north'})
statusData = next(statusRow for statusRow in ownerView["status"] if statusRow["device"] == "s-one")
check("its state row says who runs it, since when, and how many questions wait", [statusData[fieldName] for fieldName in ("member", "started", "waiting")], ["keeper-x", "2026-11-20 10:00 +0200", "2"])
check("a session whose pause is asked and does not hold yet says so, another one nothing", {statusRow["device"]: statusRow.get("pause") for statusRow in ownerView["status"]}, {"s-one": "asked", "s-two": ""})
check("who may not pause is not told of it", ["pause" in statusRow for statusRow in seen("hal", "tier-client")["status"]], [False])
heldResult = subprocess.run(["awk", "-f", os.path.join(rigFolder, "AgentsRigJsonEmit.awk"), "-f", os.path.join(rigFolder, "AgentsRigPortalModel.awk")], input="session\ts-held\tHeld\tpaused\npause\ts-held\nsession\ts-run\tRun\tpaused\n", capture_output=True, text=True, env=dict(os.environ, LC_ALL="C"))
check("one whose runs all hold says that, and one held by its run alone has no pause to end", {statusRow["device"]: statusRow.get("pause") for statusRow in json.loads(heldResult.stdout)["status"]}, {"s-held": "held", "s-run": ""})
threadRows = "".join("session\ts-%s\tOne\t%s%s\t%s\n" % (controlWord, stateWord, "\t-" * 6, controlWord.partition("-")[0]) for stateWord, controlWord in (("running", "alive"), ("running", "gone"), ("waiting", "none"), ("finished", "gone-over")))
threadResult = subprocess.run(["awk", "-f", os.path.join(rigFolder, "AgentsRigJsonEmit.awk"), "-f", os.path.join(rigFolder, "AgentsRigPortalModel.awk")], input=threadRows, capture_output=True, text=True, env=dict(os.environ, LC_ALL="C"))
check("a session that goes on with nothing to watch its runs says so, and one that is over does not", {statusRow["device"]: statusRow.get("control") for statusRow in json.loads(threadResult.stdout)["status"]}, {"s-alive": "", "s-gone": "gone", "s-none": "gone", "s-gone-over": ""})
check("who may not start the watcher is not told that it is gone", ["control" in statusRow for tierName, personId in (("tier-owner", "boss"), ("tier-client", "hal")) for statusRow in seen(personId, tierName)["status"][:1]], [True, False])
check("a team member stands in the workspace", [memberData["kind"] for memberData in ownerView["members"] if (memberData["group"], memberData["account"]) == (WORKSPACE, "member:keeper-x")], ["member"])

check("an admin of the team sees every group and session", (groupsOf(seen("ivy", "tier-admin")), sessionsOf(seen("ivy", "tier-admin"))), (groupsOf(ownerView), ["s-one", "s-two"]))
check("a client of the team sees the products, and no other session", (groupsOf(seen("hal", "tier-client")), sessionsOf(seen("hal", "tier-client"))), ([ACME, PRODUCT], ["s-one"]))
check("a lower tier for the product counts before the team tier", (groupsOf(seen("gil", "tier-client")), sessionsOf(seen("gil", "tier-client"))), ([ACME], []))
adaView = seen("ada", "tier-contact")
check("a tier for the product alone opens the product alone", (groupsOf(adaView), sessionsOf(adaView)), ([ACME, PRODUCT], ["s-one"]))
check("the product shows the member who works on it", [memberData["name"] for memberData in adaView["members"] if (memberData["group"], memberData["kind"]) == (PRODUCT, "member")], ["keeper-x"])
benView = seen("ben", "tier-contact")
check("a contact sees the own organisation and no session", (groupsOf(benView), benView["links"], benView["status"], benView["inbox"]), ([ACME], [], [], []))
check("a row says whom an admin may look as: a contact in use, each of whose tiers is below theirs", [sorted({memberData["account"] for memberData in seen(accountName, tierName)["members"] if "look-at" in memberData.get("offers", ())}) for accountName, tierName in (("boss", "tier-owner"), ("ivy", "tier-admin"), ("hal", "tier-client"))],
      [["ada", "ben", "eve", "gil", "hal", "ivy"], ["ada", "ben", "eve", "gil", "hal"], []])
eveText = json.dumps(seen("eve", "tier-contact"))
check("a person of another organisation finds nobody of this one", [wordText for wordText in ("acme", "Acme", "boss", "ada", "rmm2", "s-one", "keeper-x") if wordText in eveText], [])
check("the rig knows every address of its contacts, and no person is sent them", (sorted(rowData["address"] for rowData in portalApi.modelData.get("addresses", [])), "ada@example.org" in json.dumps(ownerView)), (["ada.two@example.org", "ada@example.org"], False))
check("a person nobody recorded sees nothing", [listName for listName, listRows in seen("stranger", "tier-moot").items() if listRows], [])

check("a question to the human-owner waits for the owner", [(entryData["id"], entryData["kind"], entryData["name"], entryData["note"], entryData["device"]) for entryData in ownerView["inbox"]], [(askId("ask-owner"), "question", 'May the "fleet" be restarted tonight?', "keeper-x", "s-one")])
check("nothing waits for a suspended owner, who stands with the tier on record and a word on it", (seen("sid", "tier-owner")["inbox"], sorted((memberData["group"], memberData["tier"], memberData["note"]) for memberData in ownerView["members"] if memberData["account"] == "sid")), ([], [("organisation:other", "tier-owner", "suspended"), (PRODUCT, "tier-owner", "suspended"), (WORKSPACE, "tier-owner", "suspended")]))
check("with the moment it was asked", [entryData["since"][:3] for entryData in ownerView["inbox"]], ["202"])
check("a question to a contact waits for that contact", [entryData["id"] for entryData in adaView["inbox"]], [askId("ask-ada")])
check("the owner is told the item of a question, and a contact is not", [[entryData.get("item") for entryData in personView["inbox"]] for personView in (ownerView, adaView)], [["task-20261120T0800Z-fleet"], [""]])
check("an admin finds neither", seen("ivy", "tier-admin")["inbox"], [])
subprocess.run(["bash", os.path.join(packageRoot, "sh-scripts/DistroAgentsTools.fn.sh"), "--intern-op-pending-reply-close", askId("ask-ada"), "--if-open", "--status", "reply-received", "--verdict", "the first"], capture_output=True, check=True)
portalApi.readModel()
check("an answered question leaves the inbox", (portalApi.modelFault, seen("ada", "tier-contact")["inbox"]), ("", []))

## the product maps one read builds, as the stand-in awk of the rig notes them
mapCountPath = os.path.join(scratchFolder, "map.count")
open(mapCountPath, "w").close()
portalApi.readModel()
with open(mapCountPath, encoding="utf-8") as mapCountStream:
    check("one read of the rig builds the product map once", (portalApi.modelFault, len(mapCountStream.readlines())), ("", 1))

disabledMarker = os.path.join(os.environ["MMDAPP"], ".local/agents/mdci-daemon-disabled.flag")
check("while the team services run, no notice stands", ownerView["notices"], [])
with open(disabledMarker, "w", encoding="utf-8"):
    portalApi.readModel()
check("the rig says that its team services are disabled", (portalApi.modelFault, seen("ben", "tier-contact")["notices"]), ("", [{"id": "team-disabled"}]))
check("and not to a person nobody confirmed", seen("stranger", "tier-moot")["notices"], [])
os.remove(disabledMarker)

reviewRows = "contact\tboss\tThe Owner\tacme\t-\t-\t-\t-\ttier-owner\ncontact\tben\tBen\tacme\t-\t-\t-\t-\ttier-contact\nsession\ts-three\tDone_work\tawaiting-review\t2026-11-21_09:00_+0200\nrun\ts-three\tbox3\tkeeper-x\n"
reviewModel = json.loads(subprocess.run(["awk", "-f", os.path.join(rigFolder, "AgentsRigJsonEmit.awk"), "-f", os.path.join(rigFolder, "AgentsRigPortalModel.awk")], input=reviewRows, capture_output=True, text=True, check=True).stdout)
check("a session that waits for its acceptance waits for the owner", [(entryData["account"], entryData["kind"], entryData["name"], entryData["device"]) for entryData in reviewModel["inbox"]], [("boss", "review", "Done work", "s-three")])
askedModel = json.loads(subprocess.run(["awk", "-f", os.path.join(rigFolder, "AgentsRigJsonEmit.awk"), "-f", os.path.join(rigFolder, "AgentsRigPortalModel.awk")], input=reviewRows + "PENDING-REPLY: ask-1\nowner: keeper-x\nkind: review\naddress-to: human-owner\nsession-id: s-three\nquestion: Is the work good?\n", capture_output=True, text=True, check=True).stdout)
check("and once only, by the question where its verdict is asked", [(entryData["id"], entryData["kind"], entryData["device"]) for entryData in askedModel["inbox"]], [("ask-1", "review", "s-three")])

ownerFrame = runTool("try-manage", "tier-owner", {"device": "s-one"})
check("an opened session is the frame management-start", (ownerFrame["command"], ownerFrame["arguments"]["device"], ownerFrame["arguments"]["members"]), ("management-start", "s-one", "keeper-x"))
check("it shows the owner the checklist", ownerFrame["arguments"]["steps"], [["done", "Read the fleet"], ["", "Restart it"]])
adminFrame = runTool("try-manage", "tier-admin", {"device": "s-one"})
check("an admin too", adminFrame["arguments"]["steps"], ownerFrame["arguments"]["steps"])
saidFrames = [json.loads(subprocess.run(["awk", "-v", "viewerTier=" + tierName, "-f", os.path.join(rigFolder, "AgentsRigJsonEmit.awk"), "-f", os.path.join(rigFolder, "AgentsRigPortalSessionView.awk")], input="feed\tten\t-\tkeeper-x\t-\t-\tfed\n", capture_output=True, text=True, check=True).stdout)["arguments"].get("said") for tierName in ("tier-owner", "tier-admin")]
check("what was said is for the owner alone", saidFrames, [[["keeper-x", "fed", "ten"]], None])
clientFrame = runTool("try-manage", "tier-client", {"device": "s-one"})
check("and nobody else is told that there is any", (clientFrame["arguments"]["members"], [cardName for cardName in ("steps", "said") if cardName in clientFrame["arguments"]]), ("keeper-x", []))
check("a device that is no name is refused", runTool("try-manage", "tier-owner", {"device": "../ws"}), (1, "no such device"))
check("a command that would write under a wrong name is refused", [runTool(commandName, "tier-owner", {"device": "s-one", "action": "message"}) for commandName in ("leave-group", "create-group")], [(1, "this rig does not take that command yet")] * 2)

def talkOf(queryText, roleName=""):
    ## the session and the speaker of each find
    foundFrame = runTool("talk-search", "tier-owner", {"query": queryText}, roleName)
    return [(entryData["device"], entryData["member"]) for entryData in foundFrame["arguments"]["entries"]] if isinstance(foundFrame, dict) else foundFrame


check("only the owner searches what was said", (portalApi.commandRows.get("talk-search"), runTool("talk-search", "tier-admin", {"query": "quokka fed"})), (("tool", "tier-owner", "role", "look", "hub-talk"), (1, "choose the role of one project to search what was said there")))
check("a find says who, when, in which session and what, quotes whole", runTool("talk-search", "tier-owner", {"query": "quokka fed"}),
      {"command": "talk-found", "arguments": {"query": "quokka fed", "entries": [{"device": "s-one", "member": "keeper-x", "since": "2026-11-20T10:05:00Z", "text": "The \"Quokka\" of the\nhall is fed at night"}], "more": False}})
check("the newest stands first, and a session the rig no longer lists is not searched", talkOf("QUOKKA night"), [("s-two", "magic-devops"), ("s-one", "keeper-x")])
check("in the role of one product, the sessions of that product", talkOf("quokka", PRODUCT), [("s-one", "keeper-x")])
check("in the role of two products those of both, and in the role of the team every session", (talkOf("quokka", PRODUCT + " product:none"), len(talkOf("quokka", "team"))), ([("s-one", "keeper-x")], 2))
check("in the role of the workspace, every session", len(talkOf("quokka", WORKSPACE)), 2)
check("in the role of an organisation, none", talkOf("quokka", ACME), [])
wombatFrame = runTool("talk-search", "tier-owner", {"query": "wombat"})["arguments"]
check("the newest thirty are told, and that there are more", (len(wombatFrame["entries"]), wombatFrame["entries"][0]["text"], wombatFrame["more"]), (30, "The wombat of minute 40", True))
check("a word with a backslash and a quote is a word", runTool("talk-search", "tier-owner", {"query": 'a\\n"b'})["arguments"], {"query": 'a\\n"b', "entries": [], "more": False})
check("too short, too long and two lines are refused", [talkOf(queryText) for queryText in ("qu", "q" * 201, "quokka\nnight")],
      [(1, "the search takes 3 to 200 characters"), (1, "the search takes 3 to 200 characters"), (1, "the search is one line")])

os.environ["MDAT_DATA_ROOT"] = os.path.join(scratchFolder, "no-such-data")
portalApi.readModel()
check("a rig that cannot be read keeps the last model, and says so", (portalApi.modelFault, sessionsOf(seen("boss", "tier-owner"))), ("the rig could not answer", ["s-one", "s-two"]))

print("%d PASS, %d FAIL" % (caseCounts["PASS"], caseCounts["FAIL"]))
sys.exit(1 if caseCounts["FAIL"] else 0)
