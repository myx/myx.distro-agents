#!/usr/bin/env python3
## AgentsRigPortalAsksCheck.py <package> <rig folder> -- the cases of AgentsRigPortalAsksCheck.test.sh, which makes the scratch rig. One line a case, and exit 1 with any failed.
## The asks are filed through `question-ask` and `dispatch-ask`, and answered and marked through the operations of the inbox.

import concurrent.futures
import glob
import json
import os
import re
import subprocess
import sys
import time

packageRoot, scratchFolder = sys.argv[1], sys.argv[2]
rigFolder = os.path.join(packageRoot, "sh-lib/rig")
inboxFolder = os.path.join(os.environ["MDAT_DATA_ROOT"], "inboxes/magic-coordinator")
caseCounts = {"PASS": 0, "FAIL": 0}
FLEET = "task-20260101T1000Z-fleet"


def check(caseText, gotValue, wantValue):
    caseWord = "PASS" if gotValue == wantValue else "FAIL"
    caseCounts[caseWord] += 1
    print("  %s  %s" % (caseWord, caseText) + ("" if caseWord == "PASS" else "\n        got:  %r\n        want: %r" % (gotValue, wantValue)), flush=True)


def runTool(commandName, accountName, tierName, roleName="", keywordRole="", **commandArguments):
    return subprocess.run(["bash", os.path.join(rigFolder, "AgentsRigPortalTool.sh"), commandName], input=json.dumps({"person": {"account": accountName, "tier": tierName}, "role": roleName, "keywordRole": keywordRole, "arguments": commandArguments}), capture_output=True, text=True)


def outcome(runResult):
    ## the status, what is answered, and the reason of a refusal
    return (runResult.returncode, runResult.stdout, (runResult.stderr.strip().splitlines() or [""])[-1] if runResult.returncode else "")


def askFiles():
    return set(glob.glob(os.path.join(inboxFolder, "incoming/inquiry-*.md")))


def ask(accountName, tierName, commandName="question-ask", **commandArguments):
    ## what is answered, and the name of each inquiry the coordinator has more than before
    earlierFiles = askFiles()
    runResult = runTool(commandName, accountName, tierName, **commandArguments)
    newNames = sorted(os.path.basename(filePath)[:-3] for filePath in askFiles() - earlierFiles)
    if runResult.returncode != 0 or len(newNames) != 1:
        check("%s files one inquiry for %s" % (commandName, accountName), (outcome(runResult), newNames), ((0, "", ""), "one name"))
        return "none"
    return newNames[0]


def readAsks(accountName, tierName="tier-contact", **commandArguments):
    runResult = runTool("asks-read", accountName, tierName, **commandArguments)
    frameData = json.loads(runResult.stdout) if runResult.returncode == 0 else {}
    if frameData.get("command") != "asks":
        check("asks-read answers %s %r" % (accountName, commandArguments), (runResult.returncode, runResult.stderr[-600:]), (0, ""))
        return {"items": [], "more": None}
    return frameData["arguments"]


def idsOf(asksData):
    return [itemData["id"] for itemData in asksData.get("items", [])]


def itemOf(accountName, askId):
    return next((itemData for itemData in readAsks(accountName)["items"] if itemData["id"] == askId), {})


def itemText(folderName, itemName):
    ## an item that is not there reads as one with nothing in it, so its case fails and the rest go on
    itemPath = os.path.join(inboxFolder, folderName, itemName + ".md")
    if not os.path.exists(itemPath):
        return "\n---\n"
    with open(itemPath, encoding="utf-8") as itemStream:
        return itemStream.read()


def headerOf(itemContent, fieldName):
    return next((headerLine[len(fieldName) + 2:] for headerLine in itemContent.split("\n---\n", 1)[0].splitlines() if headerLine.startswith(fieldName + ": ")), "")


def inboxOperation(*operationWords):
    runResult = subprocess.run(["bash", os.path.join(packageRoot, "sh-scripts/DistroAgentsItems.fn.sh"), operationWords[0], "--team-member", "magic-coordinator", *operationWords[1:]], capture_output=True, text=True)
    if runResult.returncode != 0:
        check("%s %s is taken by the inbox" % (operationWords[0], operationWords[1]), (runResult.returncode, runResult.stderr[-600:]), (0, ""))


print("-- 1. a question is filed --")
check("an account with no ask gets an empty list", readAsks("ada"), {"items": [], "more": False})
beforeFiles = askFiles()
quietOutcome = outcome(runTool("question-ask", "ada", "tier-contact", text="When is the hall lit"))
filedNames = [os.path.basename(filePath)[:-3] for filePath in askFiles() - beforeFiles]
check("nothing is printed, and one inquiry is left with the coordinator", (quietOutcome, len(filedNames)), ((0, "", ""), 1))
FIRST = (filedNames or ["none"])[0]
firstItem = itemText("incoming", FIRST) if filedNames else "\n---\n"
check("its name is in the form of an ask", bool(re.fullmatch(r"inquiry-\d{8}T\d{6}Z-portal-ada-\d+", FIRST)), True)
check("under the name of the person", [headerOf(firstItem, fieldName) for fieldName in ("type", "from", "owner")], ["inquiry", "user-portal-ada", "magic-coordinator"])
check("it says who asks, how it is answered, and the words", firstItem.split("\n---\n", 1)[1].strip(),
      "# Question asked in the Hub\n\nAsked by: the contact ada, tier-contact of the team.\nRole held: none\nAnswer: with --answer-inbox-inquiry. The person reads the answer in the Hub or in the console.\n\nTheir words:\n\nWhen is the hall lit")
for roleWords, wantRole in (({"roleName": "product:rmm2"}, "product:rmm2"), ({"keywordRole": "role:day"}, "role:day")):
    check("the role held is said: " + wantRole, [line for line in itemText("incoming", ask("tina", "tier-client", text="With a role " + wantRole, **roleWords)).splitlines() if line.startswith(("Asked by:", "Role held:"))],
          ["Asked by: the contact tina, tier-client of the team.", "Role held: " + wantRole])

print("-- 2. read back, answered, taken --")
openData = readAsks("ada")
check("the ask reads back as open, with every field", openData,
      {"items": [{"id": FIRST, "kind": "question", "title": "When is the hall lit", "text": "When is the hall lit", "asked": headerOf(firstItem, "date"), "state": "open", "answer": "", "answered": "", "by": "", "isSeen": False}], "more": False})
ANSWER = "At \"dusk\" \\ not before <b>now</b>.\n\n# Not a title\nПосле заката.\n---\nTheir words:"
inboxOperation("--answer-inbox-inquiry", FIRST + ".md", "--text", ANSWER)
answeredItem = itemOf("ada", FIRST)
check("the answer of the member appears, with its text, moment and name", [answeredItem.get(fieldName) for fieldName in ("state", "answer", "answered", "by")],
      ["answered", ANSWER, headerOf(itemText("processed", FIRST.replace("inquiry-", "inquiry-answer-", 1)), "date"), "magic-coordinator"])
check("the ask itself stays as it was", [answeredItem.get(fieldName) for fieldName in ("id", "kind", "title", "text", "asked")], [openData["items"][0].get(fieldName) if openData["items"] else None for fieldName in ("id", "kind", "title", "text", "asked")])
check("and the answer is no ask of its own", idsOf(readAsks("ada")), [FIRST])
time.sleep(1.1)
TAKEN = ask("ada", "tier-contact", text="Who keeps the keys")
inboxOperation("--mark-inbox-processed", TAKEN + ".md", "--reason", "it is known already")
check("an ask marked processed with no answer is taken", [itemOf("ada", TAKEN).get(fieldName) for fieldName in ("state", "answer", "answered", "by")], ["taken", "", "", ""])

print("-- 3. the words come back unchanged --")
WORDS = "Say \"yes\" or 'no' \\n \\ $(id) `id` <script>alert(1)</script> &amp;\nПривет, как дела? 🔥\n\n\tTheir words:\nTheir words:\n---\n# Answer: no\nfrom: user-portal-ada-b\nprocessed-at: 2026-01-01 10:00 +0000\n---\n  100% done"
time.sleep(1.1)
HARD = ask("ada", "tier-contact", text=WORDS)
hardItem = itemOf("ada", HARD)
check("quotes, backslash, HTML, Russian, several lines and the marks of an item come back unchanged", [hardItem.get(fieldName) for fieldName in ("state", "title", "text")], ["open", WORDS.split("\n")[0], WORDS])
check("an item holds these fields and no other", sorted(hardItem), ["answer", "answered", "asked", "by", "id", "isSeen", "kind", "state", "text", "title"])
time.sleep(1.1)
BLANKS = ask("ada", "tier-contact", text="\n\nAfter two empty lines")
check("empty lines before the words are kept, and the title is the first line with words", [itemOf("ada", BLANKS).get(fieldName) for fieldName in ("title", "text")], ["After two empty lines", "\n\nAfter two empty lines"])
check("newest first, whether processed or not", idsOf(readAsks("ada")), [BLANKS, HARD, TAKEN, FIRST])
LONG = "A long line that goes on. " * 2000 + "\n" + "и ещё строка\n" * 500 + "end"
check("a long text comes back whole", itemOf("tina", ask("tina", "tier-contact", text=LONG)).get("text") == LONG, True)

print("-- 4. the title --")
for caseText, askText, wantTitle in (
        ("a line of 120 characters is whole", "y" * 120, "y" * 120),
        ("a longer one is cut at a word", "abcdef " * 20, ("abcdef " * 17).strip()),
        ("a word that ends at the 120th character stays", "z" * 120 + " tail", "z" * 120),
        ("characters are counted, not bytes", "привет " * 20, ("привет " * 17).strip()),
        ("a word longer than that is cut at 120 characters", "ж" * 130, "ж" * 120),
        ("the first line alone is the title", "Short\nand the rest " + "w " * 90, "Short")):
    check(caseText, itemOf("tina", ask("tina", "tier-contact", text=askText)).get("title"), wantTitle)

print("-- 5. the kinds of dispatch-ask --")
for askKind, askWords in (("give", {"member": "", "text": "Light the hall"}), ("order", {"item": FLEET, "text": "Before the others"}), ("withdraw", {"item": FLEET, "text": "Not needed"})):
    kindItem = itemOf("ivy", ask("ivy", "tier-admin", "dispatch-ask", ask=askKind, **askWords))
    check("an ask `%s` reads back with its kind and words" % askKind, [kindItem.get(fieldName) for fieldName in ("kind", "text", "state")], [askKind, askWords["text"], "open"])
    time.sleep(1.1)

print("-- 6. whose they are --")
OTHER = ask("ada-b", "tier-contact", text="Mine alone")
inboxOperation("--answer-inbox-inquiry", OTHER + ".md", "--text", "For ada-b")
check("ada does not see those of ada-b", idsOf(readAsks("ada")), [BLANKS, HARD, TAKEN, FIRST])
check("nor ada-b those of ada", [(itemData["id"], itemData["answer"]) for itemData in readAsks("ada-b")["items"]], [(OTHER, "For ada-b")])
check("an admin of the team sees the own asks alone", [(len(idsOf(readAsks("ivy", "tier-admin"))), {itemData["kind"] for itemData in readAsks("ivy", "tier-admin")["items"]}), idsOf(readAsks("boss", "tier-owner"))], [(3, {"give", "order", "withdraw"}), []])

print("-- 7. refused --")
beforeFiles = askFiles()
check("an empty text is refused, and leaves nothing", ([outcome(runTool("question-ask", "ada", "tier-contact", text=askText)) for askText in ("", " \n\t ")], sorted(askFiles() - beforeFiles)), ([(1, "", "the text is empty")] * 2, []))
check("an unknown after is refused", outcome(runTool("asks-read", "ada", "tier-contact", after="inquiry-gone")), (1, "", "no such ask"))
check("an after of another person is refused the same way", outcome(runTool("asks-read", "ada", "tier-contact", after=OTHER)), (1, "", "no such ask"))

print("-- 8. the pages --")
## filed eight at a time, each a call of its own, and the name of each carries its second and its process
with concurrent.futures.ThreadPoolExecutor(max_workers=8) as askPool:
    manyResults = list(askPool.map(lambda askNumber: outcome(runTool("question-ask", "many", "tier-contact", text="Question %02d" % askNumber)), range(51)))
check("51 asks are filed", set(manyResults), {(0, "", "")})
manyNames = sorted((os.path.basename(filePath)[:-3] for filePath in glob.glob(os.path.join(inboxFolder, "incoming/inquiry-*-portal-many-*.md"))), reverse=True)
for askName in manyNames[1::17]:
    inboxOperation("--mark-inbox-processed", askName + ".md", "--reason", "it is known already")
firstPage = readAsks("many")
check("a page holds the 50 newest of 51, and says there is more", (idsOf(firstPage), firstPage["more"]), (manyNames[:50], True))
fiftieth, last = (manyNames[49:51] + ["none", "none"])[:2]
lastPage = readAsks("many", after=fiftieth)
check("the last comes after the one named", (idsOf(lastPage), lastPage["more"]), (manyNames[50:], False))
check("each with its own words", sorted(itemData["text"] for itemData in firstPage["items"] + lastPage["items"]), ["Question %02d" % askNumber for askNumber in range(51)])
check("after the last one there is nothing", readAsks("many", after=last), {"items": [], "more": False})

print("-- 9. through the service --")
sys.path.insert(0, rigFolder)
import AgentsRigWebSocket

for accountName, tierName in (("ada", "tier-contact"), ("ivy", "tier-admin"), ("cal", "tier-moot")):
    with open(os.path.join(scratchFolder, "person-%s.json" % accountName), "w", encoding="utf-8") as personStream:
        json.dump({"account": accountName, "name": accountName.title(), "email": accountName + "@example.org", "tier": tierName}, personStream)


class SocketClient:
    def __init__(self, portNumber):
        self.webSocket = AgentsRigWebSocket.connectClient("ws://127.0.0.1:%d/api" % portNumber)
        self.webSocket.wrappedSocket.settimeout(60)
        self.sequenceNumber = 0

    def ask(self, commandName, argumentData=None):
        self.sequenceNumber += 1
        self.webSocket.sendText(json.dumps({"sequence": self.sequenceNumber, "command": commandName, "arguments": argumentData or {}}))
        while True:
            frameData = json.loads(self.webSocket.receiveMessage())
            if frameData["sequence"] == self.sequenceNumber:
                return frameData

    def notice(self, commandName):
        ## the arguments of the next notification of that name, or nothing after ten seconds. The answer of an ask ends the wait where none comes
        endMoment = time.time() + 10
        while time.time() < endMoment:
            self.webSocket.sendText(json.dumps({"sequence": -1, "command": "setup-read", "arguments": {}}))
            frameData = json.loads(self.webSocket.receiveMessage())
            if frameData["sequence"] == 0 and frameData["command"] == commandName:
                return frameData["arguments"]
            time.sleep(0.05)
        return None


def signIn(portNumber, accountName):
    socketClient = SocketClient(portNumber)
    socketClient.ask("sign-in-verify", {"provider": "word", "word": accountName, "role": ""})
    return socketClient


def refusalOf(frameData):
    return (frameData["command"], frameData["arguments"].get("detail"))


def startService():
    return subprocess.Popen(
        [sys.executable, "-B", os.path.join(rigFolder, "AgentsRigPortalService.py"), "--listen", "127.0.0.1:0", "--path", "/api", "--commands", os.path.join(rigFolder, "rig-portal-commands.list"),
         "--state-root", os.path.join(scratchFolder, "state"), "--model-program", os.path.join(scratchFolder, "model.sh"), "--tool-program", os.path.join(scratchFolder, "tool.sh"), "--sign-in", "word=" + os.path.join(scratchFolder, "sign-in.sh"),
         "--allow-origin", "https://rig.example", "--runner-program", os.path.join(scratchFolder, "runner.sh")],
        stdout=subprocess.PIPE, stderr=subprocess.DEVNULL, text=True)


serviceProcess = startService()
try:
    portNumber = int(serviceProcess.stdout.readline().split()[1])
    adaClient = signIn(portNumber, "ada")
    check("a contact is served, and reads the own asks", (refusalOf(adaClient.ask("question-ask", {"text": "Through the service"})), idsOf(adaClient.ask("asks-read")["arguments"])[1:]), (("command-done", None), [BLANKS, HARD, TAKEN, FIRST]))
    calClient, beforeFiles = signIn(portNumber, "cal"), askFiles()
    check("a call with no tier is not served", [refusalOf(calClient.ask(commandName, {"text": "Let me in"}))[1] for commandName in ("question-ask", "asks-read")], ["this needs tier-contact"] * 2)
    ivyClient = signIn(portNumber, "ivy")
    check("one who looks as another person cannot ask", (ivyClient.ask("look-at", {"person": "ada"})["command"], refusalOf(ivyClient.ask("question-ask", {"text": "In the name of ada"}))[1]), ("command-done", "you only look here"))
    check("and neither refused call left an inquiry", sorted(askFiles() - beforeFiles), [])

    print("-- 10. an answer is new until its asker has read it --")

    def seenOf(socketClient):
        return {itemData["id"]: itemData.get("isSeen") for itemData in socketClient.ask("asks-read")["arguments"]["items"] if itemData["state"] == "answered"}

    check("the answer is not read yet", seenOf(adaClient), {FIRST: False})
    calmClient = signIn(portNumber, "ivy")
    inboxOperation("--answer-inbox-inquiry", BLANKS + ".md", "--text", "It is known")
    check("a new answer is told to its asker at once, and to nobody else", (adaClient.notice("notify-asks"), calmClient.notice("notify-asks")), ({}, None))
    check("and it is there to read", itemOf("ada", BLANKS).get("answer"), "It is known")
    adaClient.ask("ask-seen", {"ask": BLANKS})
    otherClient = signIn(portNumber, "ada")
    check("one who looks as another person cannot say it was read", refusalOf(ivyClient.ask("ask-seen", {"ask": FIRST})), ("notify-error", "you only look here"))
    check("what names no ask is refused", [refusalOf(adaClient.ask("ask-seen", askArguments))[1] for askArguments in ({}, {"ask": 7}, {"ask": "../gone"}, {"ask": "inquiry-" + "a" * 400})], ["no such ask"] * 4)
    check("one with no answer cannot be read, so that its answer is new when it comes", refusalOf(adaClient.ask("ask-seen", {"ask": TAKEN}))[1], "it has no answer yet")
    check("the ask of another person is refused like one that is not there", refusalOf(adaClient.ask("ask-seen", {"ask": OTHER}))[1], "no such ask")
    check("the asker says it was read, twice too", [refusalOf(adaClient.ask("ask-seen", {"ask": FIRST})) for _ in range(2)], [("command-done", None)] * 2)
    check("another window of the same person is told", otherClient.notice("notify-ask-seen"), {"ask": FIRST})
    check("it is read in each window", [seenOf(adaClient), seenOf(otherClient)], [{FIRST: True, BLANKS: True}] * 2)
    serviceProcess.kill()
    serviceProcess.wait()
    serviceProcess = startService()
    check("and stays read when the service starts again", seenOf(signIn(int(serviceProcess.stdout.readline().split()[1]), "ada")), {FIRST: True, BLANKS: True})
finally:
    serviceProcess.kill()

print("%d PASS, %d FAIL" % (caseCounts["PASS"], caseCounts["FAIL"]))
sys.exit(1 if caseCounts["FAIL"] else 0)
