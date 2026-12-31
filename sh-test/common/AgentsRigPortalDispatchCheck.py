#!/usr/bin/env python3
## AgentsRigPortalDispatchCheck.py <package> <rig folder> -- the cases of AgentsRigPortalDispatchCheck.test.sh, which makes the scratch rig. One line a case, and exit 1 with any failed.

import glob
import json
import os
import subprocess
import sys

rigFolder = os.path.join(sys.argv[1], "sh-lib/rig")
caseCounts = {"PASS": 0, "FAIL": 0}
FLEET, ZETA, INNER, BOTH = "task-20260101T1000Z-fleet", "task-20260102T1000Z-zeta", "task-20260103T1000Z-inner", "task-20260104T1000Z-both"


def check(caseText, gotValue, wantValue):
    caseWord = "PASS" if gotValue == wantValue else "FAIL"
    caseCounts[caseWord] += 1
    print("  %s  %s" % (caseWord, caseText) + ("" if caseWord == "PASS" else "\n        got:  %r\n        want: %r" % (gotValue, wantValue)), flush=True)


def askBoard(commandName, answerName, accountName, tierName, roleName, commandArguments):
    ## the arguments of the frame, or the exit status and the reason of a refusal
    runResult = subprocess.run(["bash", os.path.join(rigFolder, "AgentsRigPortalTool.sh"), commandName],
                               input=json.dumps({"person": {"account": accountName, "tier": tierName}, "role": roleName, "arguments": commandArguments}), capture_output=True, text=True)
    if runResult.returncode != 0:
        return runResult.returncode, (runResult.stderr.strip().splitlines() or [""])[-1]
    frameData = json.loads(runResult.stdout)
    if frameData["command"] != answerName:
        sys.exit("⛔ ERROR: no answer of the board: %r" % frameData)
    return frameData["arguments"]


def mapBuilds(askCall):
    ## the product maps one call builds, as the stand-in awk of the rig notes them
    countPath = os.path.join(sys.argv[2], "map.count")
    open(countPath, "w").close()
    askCall()
    with open(countPath, encoding="utf-8") as countStream:
        return len(countStream.readlines())


def readBoard(accountName, tierName, stateName="", roleName="", afterItem=""):
    return askBoard("dispatch-read", "dispatch-items", accountName, tierName, roleName, {"state": stateName, "after": afterItem})


def openItem(accountName, tierName, itemName, roleName=""):
    return askBoard("dispatch-open", "dispatch-item", accountName, tierName, roleName, {"item": itemName})


def askWork(accountName, tierName, roleName="", **askedValues):
    ## what is answered, and the text of each inquiry the coordinator has more than before
    inboxPattern = os.path.join(os.environ["MDAT_DATA_ROOT"], "inboxes/magic-coordinator/incoming/inquiry-*.md")
    earlierFiles = set(glob.glob(inboxPattern))
    runResult = subprocess.run(["bash", os.path.join(rigFolder, "AgentsRigPortalTool.sh"), "dispatch-ask"],
                               input=json.dumps({"person": {"account": accountName, "tier": tierName}, "role": roleName, "arguments": askedValues}), capture_output=True, text=True)
    newFiles = sorted(set(glob.glob(inboxPattern)) - earlierFiles)
    return (runResult.returncode, runResult.stdout, (runResult.stderr.strip().splitlines() or [""])[-1] if runResult.returncode else ""), [open(filePath, encoding="utf-8").read() for filePath in newFiles]


def bodyOf(itemText):
    return itemText.split("\n---\n", 1)[1].strip()


def namesOf(boardData):
    return [itemData["id"] for itemData in boardData["items"]]


ownerBoard = readBoard("boss", "tier-owner")
check("the owner sees every open item, the newest first", namesOf(ownerBoard), [BOTH, INNER, ZETA, FLEET])
check("with the number of each state", ownerBoard["counts"], {"running": 1, "blocked": 1, "backlog": 2})
fleetItem = ownerBoard["items"][-1]
check("an item says its title, quotes and backslash whole, its state and its owner", [fleetItem[fieldName] for fieldName in ("title", "state", "type", "owner", "date", "products")],
      ['Care for the "fleet" \\ north', "running", "task", "keeper-x", "2026-01-01 10:00 +0200", "rmm2"])
zetaItem = ownerBoard["items"][2]
check("and what it waits for and is blocked by", (zetaItem["waits"], zetaItem["blockedBy"]), ("waits for the secret-word of the vendor", FLEET))
blockedBoard = readBoard("boss", "tier-owner", "blocked")
check("one state gives its items, and the numbers of all", (blockedBoard["state"], namesOf(blockedBoard), blockedBoard["counts"]), ("blocked", [ZETA], ownerBoard["counts"]))
check("an admin of the team sees the whole board", namesOf(readBoard("ivy", "tier-admin")), [BOTH, INNER, ZETA, FLEET])
check("an admin in the role of one product sees that product", namesOf(readBoard("ivy", "tier-admin", roleName="product:rmm2")), [BOTH, FLEET])
check("an item says who is to accept it, and a blank before a name is dropped", [(itemData["reviewBy"], itemData["blockedBy"]) for itemData in ownerBoard["items"][:2]], [("", ""), ("magic-architect", FLEET)])
check("the page after an item holds what is older, and the numbers of all", (namesOf(readBoard("boss", "tier-owner", afterItem=INNER)), readBoard("boss", "tier-owner", afterItem=INNER)["counts"]), ([ZETA, FLEET], ownerBoard["counts"]))
check("also after an item that went since, and nothing after the last", [namesOf(readBoard("boss", "tier-owner", afterItem=itemName)) for itemName in ("task-20260102T2000Z-gone", FLEET)], [[ZETA, FLEET], []])
check("a page shows a client no more than the first one", namesOf(readBoard("ada", "tier-contact", afterItem=BOTH)), [FLEET])

adaBoard = readBoard("ada", "tier-contact")
check("a client of one product sees its items alone", (namesOf(adaBoard), adaBoard["counts"]), ([BOTH, FLEET], {"running": 1, "backlog": 1}))
check("and is told of no other product", [itemData["products"] for itemData in adaBoard["items"]], ["rmm2", "rmm2"])
halBoard = readBoard("hal", "tier-client")
check("a client of the team sees every product, and not the own work of the team", namesOf(halBoard), [BOTH, ZETA, FLEET])
check("and never what the team wrote of the wait", [wordText for wordText in ("secret-word", "secret-body", "magic-tester", INNER) if wordText in json.dumps(halBoard)], [])
check("a lower tier for a product counts before the team tier", namesOf(readBoard("gil", "tier-client")), [BOTH, ZETA])
check("in the role of the team its owner and its admin see all, and anyone else what is held at the tier of the team", [namesOf(readBoard(accountName, tierName, roleName="team")) for accountName, tierName in (("boss", "tier-owner"), ("ivy", "tier-admin"), ("hal", "tier-client"), ("gil", "tier-client"), ("ada", "tier-contact"))],
      [[BOTH, INNER, ZETA, FLEET]] * 2 + [[BOTH, ZETA, FLEET], [BOTH, ZETA], []])
check("in the role of two products both are seen, and nothing of no product", namesOf(readBoard("ivy", "tier-admin", roleName="product:rmm2 product:zeta")), [BOTH, ZETA, FLEET])
check("a contact with no product sees nothing, no number either", [readBoard(accountName, tierName)[fieldName] for accountName, tierName in (("ben", "tier-contact"), ("stranger", "tier-moot")) for fieldName in ("items", "counts")], [[], {}, [], {}])
check("a state that is no open one is refused", [readBoard("boss", "tier-owner", stateName) for stateName in ("processed", "../vault")], [(1, "no such state of the board")] * 2)

check("a read of the board builds the product map once: for the owner and for a client of one product", [mapBuilds(lambda: readBoard(accountName, tierName)) for accountName, tierName in (("boss", "tier-owner"), ("ada", "tier-contact"))], [1, 1])

openedText = '# Care for the "fleet" \\ north\n\nThe text of the item, secret-body.\n'
check("the owner and an admin of the team open the text of an item, with no header line", [openItem(accountName, tierName, FLEET) for accountName, tierName in (("boss", "tier-owner"), ("ivy", "tier-admin"))],
      [{"id": FLEET, "state": "running", "text": openedText, "more": False}] * 2)
check("nobody else opens it, nor an admin in the role of another product", [openItem(accountName, tierName, FLEET, roleName) for accountName, tierName, roleName in (("hal", "tier-client", ""), ("ada", "tier-contact", ""), ("ivy", "tier-admin", "product:zeta"))],
      [(1, "the text of an item is open to the team alone")] * 3)
check("an admin of one product opens the items of that product, in any role that shows them", [isinstance(openItem("kim", "tier-contact", itemName, roleName), dict) for itemName, roleName in ((FLEET, ""), (BOTH, ""), (FLEET, "product:rmm2"), (ZETA, ""), (INNER, ""), (BOTH, "product:zeta"))], [True, True, True, False, False, False])
check("in the role of the team its admin opens every item, and an admin of one product none", [isinstance(openItem(accountName, tierName, itemName, "team"), dict) for accountName, tierName, itemName in (("ivy", "tier-admin", INNER), ("kim", "tier-contact", FLEET))], [True, False])
check("in the role of two products the items of both open", isinstance(openItem("ivy", "tier-admin", ZETA, "product:rmm2 product:zeta"), dict), True)
check("an item repeats nothing that the offers of the role say", [sorted(readBoard(accountName, tierName)["items"][0]) for accountName, tierName in (("boss", "tier-owner"), ("kim", "tier-contact"))],
      [["blockedBy", "date", "id", "owner", "products", "reviewBy", "state", "title", "type", "waits"]] * 2)
check("who may not open an item is not told whether it is there", openItem("kim", "tier-contact", "task-none"), (1, "the text of an item is open to the team alone"))
check("an item that is not there, and a path, are refused", [openItem("boss", "tier-owner", itemName) for itemName in ("task-none", "../running/" + FLEET, "")], [(1, "no such item")] * 3)
longText = "---\ntype: task\n---\n\n" + "a" * 9 + "\n---\n" + "b" * 9 + "\nc\n"
cutItem = json.loads(subprocess.run(["awk", "-v", "textLimit=14", "-f", os.path.join(rigFolder, "AgentsRigJsonEmit.awk"), "-f", os.path.join(rigFolder, "AgentsRigPortalDispatchItem.awk")], input=longText, capture_output=True, text=True, check=True).stdout)["arguments"]
check("a long text is cut at a line, nothing after the cut, and it says so", (cutItem["text"], cutItem["more"]), ("a" * 9 + "\n---\n", True))

def answerLine():
    return "Answer: with --answer-inbox-inquiry. The person reads the answer in the Hub or in the console.\n\nTheir words:\n\n"


WORK_TEXT = "Light the \"hall\" $(id) `id`\n---\nand the office, 100% \\n"
workAnswer, workItems = askWork("ivy", "tier-admin", ask="give", member="keeper-x", text=WORK_TEXT)
check("work is asked of the coordinator, once, and nothing else is answered", (workAnswer, len(workItems)), ((0, "", ""), 1))
workItems = workItems or ["\n---\n"]
check("under the name of the person", [headerLine for headerLine in workItems[0].splitlines() if headerLine.startswith(("type: ", "from: ", "owner: "))], ["type: inquiry", "from: user-portal-ivy", "owner: magic-coordinator"])
check("with the member wished, who asks by what right, and the words whole", bodyOf(workItems[0]),
      "# Work asked for in the Hub\n\nAsked by: the contact ivy, tier-admin of the team.\nMember wished: keeper-x\n" + answerLine() + WORK_TEXT)
check("a second work on the same day stands by itself", len(askWork("ivy", "tier-admin", ask="give", member="", text="Light the hall")[1]), 1)
orderAnswer, orderItems = askWork("kim", "tier-contact", "product:rmm2", ask="order", item=FLEET, text="Before the others")
check("an admin of one product asks for another order of its item, in that role", (orderAnswer, [bodyOf(itemText) for itemText in orderItems]),
      ((0, "", ""), ["# Another order of work asked for in the Hub\n\nAsked by: the contact kim, an admin of product:rmm2.\nBoard item: " + FLEET + "\n" + answerLine() + "Before the others"]))
check("an item is asked back", [bodyOf(itemText) for itemText in askWork("boss", "tier-owner", ask="withdraw", item=ZETA, text="Not needed")[1]],
      ["# Work asked back in the Hub\n\nAsked by: the contact boss, tier-owner of the team.\nBoard item: " + ZETA + "\n" + answerLine() + "Not needed"])
check("with no role chosen an admin of one product asks about its item, and gives no work to the team", [(askAnswer, len(askItems)) for askAnswer, askItems in (askWork("kim", "tier-contact", ask="order", item=FLEET, text="Before the others"), askWork("kim", "tier-contact", ask="give", member="", text="Light the hall"))],
      [((0, "", ""), 1), ((1, "", "choose the role this work is for"), 0)])
check("who asks is named by the role: the tier of the team, or each of its products", [[bodyOf(itemText).splitlines()[2] for itemText in askWork("ivy", "tier-admin", roleName, ask="give", member="", text="Light the hall")[1]] for roleName in ("team", "product:rmm2 product:zeta")],
      [["Asked by: the contact ivy, tier-admin of the team."], ["Asked by: the contact ivy, an admin of product:rmm2, product:zeta."]])
check("in the role of the team an admin of one product gives no work", askWork("kim", "tier-contact", "team", ask="give", member="", text="Light the hall"), ((1, "", "choose the role this work is for"), []))
check("who may not open an item asks nothing about it", [askWork(accountName, tierName, roleName, ask="withdraw", item=itemName, text="Not needed") for accountName, tierName, roleName, itemName in (("kim", "tier-contact", "product:rmm2", ZETA), ("ivy", "tier-admin", "product:zeta", FLEET))],
      [((1, "", "the text of an item is open to the team alone"), [])] * 2)
check("a wrong ask, member or item, and one with no words, leave nothing", [askWork("boss", "tier-owner", **askedValues) for askedValues in (
    {"ask": "drop", "item": FLEET, "text": "x"}, {"ask": "give", "member": "nobody-here", "text": "x"}, {"ask": "give", "member": "../keeper-x", "text": "x"}, {"ask": "order", "item": "task-none", "text": "x"}, {"ask": "give", "member": "", "text": " \n "})],
      [((1, "", reasonText), []) for reasonText in ("this rig does not take that yet", "no such member", "no such member", "no such item", "the text is empty")])

manyRows = "".join("show\t%03d\titem-%d\tbacklog\t\n" % (rowNumber, rowNumber) for rowNumber in range(4)) + "count\tbacklog\t4\n" + "".join("card\titem-%d\tTitle\ttask\tkeeper-x\t\t\t\t\n" % rowNumber for rowNumber in range(3))
cutFrame = json.loads(subprocess.run(["awk", "-v", "shownLimit=3", "-f", os.path.join(rigFolder, "AgentsRigJsonEmit.awk"), "-f", os.path.join(rigFolder, "AgentsRigPortalDispatchFrame.awk")], input=manyRows, capture_output=True, text=True, check=True).stdout)["arguments"]
check("more items than the limit are cut, and it says so", (namesOf(cutFrame), cutFrame["more"], cutFrame["counts"]), (["item-0", "item-1", "item-2"], True, {"backlog": 4}))

print("%d PASS, %d FAIL" % (caseCounts["PASS"], caseCounts["FAIL"]))
sys.exit(1 if caseCounts["FAIL"] else 0)
