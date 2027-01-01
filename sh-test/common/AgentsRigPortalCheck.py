#!/usr/bin/env python3
## AgentsRigPortalCheck.py <folder of the rig code> <scratch folder> -- the cases of AgentsRigPortalCheck.test.sh, which makes the stand-in programs in the scratch folder. One line a case, and exit 1 with any failed.

import http.client
import json
import os
import re
import signal
import socket
import subprocess
import sys
import threading
import time

codeFolder, scratchFolder = sys.argv[1:3]
sys.path.insert(0, codeFolder)
import AgentsRigWebSocket

caseCounts = {"PASS": 0, "FAIL": 0}


def check(caseText, gotValue, wantValue):
    caseWord = "PASS" if gotValue == wantValue else "FAIL"
    caseCounts[caseWord] += 1
    print("  %s  %s" % (caseWord, caseText) + ("" if caseWord == "PASS" else "\n        got:  %r\n        want: %r" % (gotValue, wantValue)), flush=True)


def scratchPath(fileName):
    return os.path.join(scratchFolder, fileName)


def writeJson(fileName, fileData):
    with open(scratchPath(fileName + ".new"), "w", encoding="utf-8") as fileStream:
        json.dump(fileData, fileStream)
    os.replace(scratchPath(fileName + ".new"), scratchPath(fileName))


def startService(guestSeconds="600", **extraSettings):
    serviceProcess = subprocess.Popen(
        [sys.executable, os.path.join(codeFolder, "AgentsRigPortalService.py"), "--listen", "127.0.0.1:0", "--path", "/api", "--commands", os.path.join(codeFolder, "rig-portal-commands.list"),
         "--state-root", scratchPath("state"), "--model-program", scratchPath("model.sh"), "--tool-program", scratchPath("tool.sh"), "--sign-in", "word=" + scratchPath("sign-in.sh"), "--console-program", scratchPath("sign-in.sh"),
         "--allow-origin", "https://rig.example", "--runner-program", scratchPath("runner.sh")],
        stdout=subprocess.PIPE, stderr=open(scratchPath("service.err"), "a"), text=True, env=dict(os.environ, MDAT_RIG_PORTAL_GUEST_SECONDS=guestSeconds, **extraSettings))
    return serviceProcess, int(serviceProcess.stdout.readline().split()[1])


class SocketClient:
    def __init__(self, portNumber):
        self.webSocket = AgentsRigWebSocket.connectClient("ws://127.0.0.1:%d/api" % portNumber)
        self.sequenceNumber = 0
        self.noticeList = []
        self.frameTexts = []

    def ask(self, commandName, argumentData=None):
        self.sequenceNumber += 1
        self.webSocket.sendText(json.dumps({"sequence": self.sequenceNumber, "command": commandName, "arguments": argumentData or {}}))
        while True:
            frameData = self.readFrame(20)
            if frameData is None or frameData["sequence"] == self.sequenceNumber:
                return frameData
            self.noticeList.append(frameData)

    def readFrame(self, waitSeconds):
        self.webSocket.wrappedSocket.settimeout(waitSeconds)
        try:
            messageText = self.webSocket.receiveMessage()
        except socket.timeout:
            return None
        self.frameTexts.append(messageText or "")
        return json.loads(messageText) if messageText else None

    def readNotices(self, waitSeconds):
        ## every notification until the socket is quiet that long
        frameData = self.readFrame(waitSeconds)
        while frameData is not None:
            self.noticeList.append(frameData)
            frameData = self.readFrame(1)
        foundNotices, self.noticeList = self.noticeList, []
        return foundNotices


def signIn(portNumber, personWord, roleName=""):
    socketClient = SocketClient(portNumber)
    return socketClient, socketClient.ask("sign-in-verify", {"provider": "word", "word": personWord, "role": roleName})


def shownIn(signedFrame):
    ## the role that counts, its tier, and the IDs in each list
    argumentData = signedFrame["arguments"]
    return [argumentData["user"].get("role"), argumentData["user"]["type"]] + [[rowData.get("id") or rowData.get("device") or rowData.get("account") for rowData in argumentData[listName]] for listName in ("groups", "members", "links", "status", "inbox")]


def request(portNumber, methodName, headerMap=None, serialRows=None, bodyText=None, requestPath="/api"):
    httpConnection = http.client.HTTPConnection("127.0.0.1", portNumber, timeout=40)
    if serialRows is not None:
        bodyText = "".join(json.dumps({"serial": serialNumber, "frame": frameData}) + "\n" for serialNumber, frameData in serialRows)
    httpConnection.request(methodName, requestPath, body=bodyText, headers=headerMap or {})
    httpAnswer = httpConnection.getresponse()
    answerText = httpAnswer.read().decode("utf-8")
    httpConnection.close()
    return httpAnswer.status, dict((headerName.lower(), headerValue) for headerName, headerValue in httpAnswer.getheaders()), answerText


def frameOf(sequenceNumber, commandName, argumentData=None):
    return {"sequence": sequenceNumber, "command": commandName, "arguments": argumentData or {}}


def poll(portNumber, sessionName, afterSerial, waitSeconds=5):
    statusCode, _, answerText = request(portNumber, "GET", {"X-Portal-Session": sessionName, "X-Portal-After": str(afterSerial), "X-Portal-Wait": str(waitSeconds)})
    return statusCode, [json.loads(answerLine) for answerLine in answerText.splitlines()]


def errorOf(frameData):
    return (frameData["command"], frameData["arguments"].get("message"), frameData["arguments"].get("detail"))


def commandsOf(frameList):
    return sorted(frameData["command"] for frameData in frameList)


def toolCalls():
    if not os.path.exists(scratchPath("tool.log")):
        return []
    with open(scratchPath("tool.log"), encoding="utf-8") as logStream:
        return logStream.read().splitlines()


modelData = {
    "groups": [{"id": "g1", "name": "One"}, {"id": "g2", "name": "Two"}, {"id": "product:p1", "kind": "product", "name": "Lamps"}, {"id": "product:p2", "kind": "product", "name": "Doors"}],
    "members": [{"account": "ada", "group": "g1", "role": "admin"}, {"account": "dan", "group": "g2", "role": "guest"},
                {"account": "cal", "group": "product:p1", "tier": "tier-admin"}, {"account": "cal", "group": "product:p2", "tier": "tier-client"}, {"account": "mia", "group": "product:p1", "tier": "tier-client"},
                {"account": "kay", "group": "product:p1", "tier": "tier-admin"}, {"account": "ned", "group": "product:p1", "tier": "tier-admin"}],
    "links": [{"device": "s1", "group": "g1", "name": "Session 1"}, {"device": "s2", "group": "g2", "name": "Session 2"}, {"device": "s8", "group": "product:p1", "name": "Session 8"}, {"device": "s9", "group": "product:p2", "name": "Session 9"}],
    "status": [{"device": "s1", "version": "1"}, {"device": "s2", "version": "1"}, {"device": "s8", "version": "1"}, {"device": "s9", "version": "1"}],
    "inbox": [{"id": "q1", "account": "ada", "desc": "a question"}, {"id": "q2", "account": "dan", "desc": "another"},
              {"id": "q3", "account": "cal", "device": "s8"}, {"id": "q4", "account": "cal", "device": "s9"}, {"id": "q5", "account": "cal", "device": ""}, {"id": "q6", "account": "mia", "device": "s8"},
              {"id": "project:o", "account": "boss", "kind": "project"}, {"id": "project:c", "account": "cal", "kind": "project"}],
}
writeJson("model.json", modelData)
for accountName, tierName in (("ada", "tier-client"), ("dan", "tier-contact"), ("boss", "tier-owner"), ("ivy", "tier-admin"), ("cal", "tier-moot")):
    writeJson("person-%s.json" % accountName, {"account": accountName, "name": accountName.title(), "email": accountName + "@example.org", "tier": tierName})
writeJson("person-cal.json", {"account": "cal", "name": "Cal", "email": "cal@example.org", "tier": "tier-moot", "tiers": {"p1": "tier-admin", "p2": "tier-client"}, "roles": {"role:support": "Support line"}})
writeJson("person-lea.json", {"account": "lea", "name": "Lea", "email": "lea@example.org", "tier": "tier-admin", "tiers": {"p1": "tier-client"}, "hidden": {"": ["hub-groups"]}})
writeJson("person-lee.json", {"account": "lee", "name": "Lee", "email": "lee@example.org", "tier": "tier-admin", "tiers": {"p1": "tier-client"}})
writeJson("person-mia.json", {"account": "mia", "name": "Mia", "email": "mia@example.org", "tier": "tier-client", "keywords": ["feature:hub-dispatch"], "tiers": {}, "roles": {"role:day": "Day", "role:night": "Night", "role:dim": "Dim"},
                             "hidden": {"": ["hub-knowledge", "hub-dispatch"], "role:night": ["hub-sessions", "hub-tasks"], "role:dim": ["hub-groups", "hub-people"]}})
writeJson("person-kay.json", {"account": "kay", "name": "Kay", "email": "kay@example.org", "tier": "tier-admin", "roles": {"role:late": "Late"}, "hidden": {"": ["hub-people"]}})
writeJson("person-ned.json", {"account": "ned", "name": "Ned", "email": "ned@example.org", "tier": "tier-client", "tiers": {"p1": "tier-admin"}})

serviceProcess, portNumber = startService()
try:
    print("-- 1. frames and rights --")
    guestClient = SocketClient(portNumber)
    guestClient.webSocket.sendText("not json")
    check("no JSON is an error, and the connection stays", errorOf(guestClient.readFrame(5)), ("notify-error", "", "the frame is no JSON"))
    guestClient.webSocket.sendText('{"sequence":true,"command":"restore-session"}')
    check("a sequence that is no number is an error", guestClient.readFrame(5)["command"], "notify-error")
    check("a command with no row is refused", errorOf(guestClient.ask("run-anything")), ("notify-error", "run-anything", "the command is not served"))
    guestClient.webSocket.sendText('{"sequence":90,"command":"\\ud800"}')
    check("half a character pair in a name does no harm", guestClient.readFrame(5)["sequence"], 90)
    check("restore with no session: sign in, with the ways offered", guestClient.ask("restore-session")["arguments"], {"code": 401, "message": "sign in", "providers": ["word"]})
    check("a guest calls no tool", (guestClient.ask("account-save", {"name": "x"})["command"], toolCalls()), ("account-expected", []))
    check("a rig with no setup says so to a guest", guestClient.ask("setup-read"), {"sequence": guestClient.sequenceNumber, "command": "setup-data", "arguments": {"stamp": "", "setup": {}}})
    writeJson("state/setup.json", {"side": "left", "logo": "one"})
    setupFrame = guestClient.ask("setup-read", {"stamp": ""})
    check("a guest gets the setup, and a new one without a restart", setupFrame["arguments"].get("setup"), {"side": "left", "logo": "one"})
    check("the same setup goes once over a connection", guestClient.ask("setup-read")["arguments"], {"stamp": setupFrame["arguments"]["stamp"]})
    check("a client that kept the setup gets its stamp alone", SocketClient(portNumber).ask("setup-read", {"stamp": setupFrame["arguments"]["stamp"]})["arguments"], {"stamp": setupFrame["arguments"]["stamp"]})
    writeJson("state/setup.json", {"side": "left", "logo": "two"})
    check("a changed setup goes again", guestClient.ask("setup-read", {"stamp": setupFrame["arguments"]["stamp"]})["arguments"].get("setup"), {"side": "left", "logo": "two"})
    writeJson("state/setup.json", ["no object"])
    check("a setup that is no object is a fault", errorOf(guestClient.ask("setup-read")), ("notify-error", "setup-read", "the rig could not answer"))
    with open(scratchPath("state/setup.json"), "w", encoding="utf-8") as setupStream:
        setupStream.write("{")
    check("a setup that is no JSON is a fault", errorOf(guestClient.ask("setup-read")), ("notify-error", "setup-read", "the rig could not answer"))
    os.remove(scratchPath("state/setup.json"))
    challengeFrame = guestClient.ask("sign-in-challenge", {"provider": "word"})
    check("a challenge names its way", (challengeFrame["command"], challengeFrame["arguments"]["provider"], len(challengeFrame["arguments"]["nonce"])), ("sign-in-challenge", "word", 32))
    check("a wrong proof is refused, with no reason given", errorOf(guestClient.ask("sign-in-verify", {"provider": "word", "word": "eve"})), ("notify-error", "sign-in-verify", "refused"))
    check("a way that is not offered is refused", errorOf(guestClient.ask("sign-in-verify", {"provider": "../x"}))[2], "no such way to sign in")
    for tryNumber in range(20):
        lastFrame = guestClient.ask("sign-in-verify", {"provider": "word", "word": "eve"})
    check("the tries of one connection are bounded", errorOf(lastFrame)[2], "too many tries on this connection")

    print("-- 2. what a person sees --")
    adaClient, adaData = signIn(portNumber, "ada")
    check("the reply has the sequence of the request", (adaData["sequence"], adaData["command"]), (1, "session-data"))
    check("the user", {fieldName: fieldValue for fieldName, fieldValue in adaData["arguments"]["user"].items() if fieldName not in ("lists", "offers")},
          {"account": "ada", "name": "Ada", "email": "ada@example.org", "type": "tier-client", "role": "tier-client:*", "roles": [{"id": "tier-client:*", "keyword": "tier-client", "tier": "tier-client", "title": "", "groups": []}]})
    check("the session lives 7 days", abs(adaData["arguments"]["expire"] - time.time() - 7 * 86400) < 60, True)
    check("only the own groups, with their members, links and status, and the own inbox", shownIn(adaData)[2:], [["g1"], ["ada"], ["s1"], ["s1"], ["q1"]])
    bossClient, bossData = signIn(portNumber, "boss")
    check("the owner and an admin of the team see every group", [[groupData["id"] for groupData in signedData["arguments"]["groups"]] for signedData in (bossData, signIn(portNumber, "ivy")[1])], [["g1", "g2", "product:p1", "product:p2"]] * 2)
    check("a project that waits for its approval is shown to who may approve it", shownIn(bossData)[-1], ["project:o"])

    print("-- 3. tools --")
    danClient, danData = signIn(portNumber, "dan")
    check("a tool answers with its frame, under the sequence of the request", (adaClient.ask("try-manage", {"device": "s1"})["command"]), "management-start")
    check("a device of another group is no device", errorOf(adaClient.ask("try-manage", {"device": "s2"})), ("notify-error", "try-manage", "no such device"))
    check("a tier too low is refused", errorOf(danClient.ask("execute-action", {"action": "stop", "device": "s2"}))[2], "this needs tier-admin")
    check("an action with no row is refused, for the owner too", errorOf(bossClient.ask("execute-action", {"action": "format", "device": "s2"}))[2], "the command is not served")
    check("the command with no action is refused too", errorOf(bossClient.ask("execute-action", {"device": "s2"}))[2], "the command is not served")
    check("none of the refused reached the tool", len(toolCalls()), 1)
    check("a tool that says nothing: done", adaClient.ask("account-save", {"name": "x", "session": "TOKEN"})["arguments"], {"command": "account-save"})
    check("the tool gets the person, and never the token", ('"account": "ada"' in toolCalls()[-1], "TOKEN" in toolCalls()[-1]), (True, False))
    check("a refusal of the tool gives its reason", errorOf(adaClient.ask("account-key-drop", {"key": "k1"}))[2], "the last key stays")
    check("a broken tool gives no inner detail", errorOf(adaClient.ask("account-keys"))[2], "the rig could not answer")
    check("nor one that bash itself ends with 1", errorOf(adaClient.ask("knowledge-search", {"query": "x"}))[2], "the rig could not answer")

    print("-- 3a. the role a window acts in --")
    def toolInput():
        return json.loads(toolCalls()[-1].split(" ", 1)[1])

    LAMP_PEOPLE = ["cal", "mia", "kay", "ned"]
    (calClient, calData), (miaClient, miaData), (kayClient, kayData) = [signIn(portNumber, personWord) for personWord in ("cal", "mia", "kay")]
    check("the roles: the tier of the team, each tier held for products once for each of them and once for all, each role by keyword. With no tier in the team there is none for it",
          [[(roleData["id"], roleData["tier"], roleData["title"]) for roleData in signedData["arguments"]["user"]["roles"]] for signedData in (miaData, calData)],
          [[("tier-client:*", "tier-client", ""), ("tier-client:product-p1", "tier-client", "Lamps"), ("role-day:*", "tier-contact", "Day"), ("role-night:*", "tier-contact", "Night"), ("role-dim:*", "tier-contact", "Dim")],
           [("tier-admin:product-p1", "tier-admin", "Lamps"), ("tier-client:product-p2", "tier-client", "Doors"), ("role-support:*", "tier-moot", "Support line")]])
    writeJson("person-ned.json", {"account": "ned", "name": "Ned", "email": "ned@example.org", "tier": "tier-contact", "tiers": {"p1": "tier-client", "p2": "tier-client"}})
    writeJson("model.json", dict(modelData, members=modelData["members"] + [{"account": "ned", "group": "product:p2", "tier": "tier-client"}]))
    time.sleep(4)
    allClient, allData = signIn(portNumber, "ned", "tier-client:*")
    check("one tier held for two products is one role over both, and one for each", [roleData["id"] for roleData in allData["arguments"]["user"]["roles"]], ["tier-contact:*", "tier-client:*", "tier-client:product-p1", "tier-client:product-p2"])
    check("the role over both shows both, at its tier", shownIn(allData)[:3], ["tier-client:*", "tier-client", ["product:p1", "product:p2"]])
    lateClient, lateData = signIn(portNumber, "kay", "role-late:*")
    check("a role by keyword gives an admin nothing of an admin", ("tasks" in lateData["arguments"]["user"]["lists"], "person-save" in lateData["arguments"]["user"]["offers"], shownIn(lateData)[2]), (False, False, ["product:p1"]))
    writeJson("person-ned.json", {"account": "ned", "name": "Ned", "email": "ned@example.org", "tier": "tier-client", "tiers": {"p1": "tier-admin"}})
    writeJson("model.json", modelData)
    time.sleep(4)
    check("one that is not held gives the first, and a product shows itself alone, with the questions of its sessions and of no session", shownIn(calData), ["tier-admin:product-p1", "tier-admin", ["product:p1"], LAMP_PEOPLE, ["s8"], ["s8"], ["q3", "q5"]])
    doorsFrame = calClient.ask("act-as", {"role": "tier-client:product-p2"})
    check("another role answers all it shows, in place of what was there", (doorsFrame["command"], shownIn(doorsFrame)), ("session-data", ["tier-client:product-p2", "tier-client", ["product:p2"], ["cal"], ["s9"], ["s9"], ["q4", "q5"]]))
    check("with the session it had", [doorsFrame["arguments"][fieldName] for fieldName in ("session", "expire")], [calData["arguments"][fieldName] for fieldName in ("session", "expire")])
    check("a session is opened again in the role the browser kept", shownIn(SocketClient(portNumber).ask("restore-session", {"session": calData["arguments"]["session"], "role": "tier-client:product-p2"}))[0], "tier-client:product-p2")
    check("what is no role gives the first too", [shownIn(calClient.ask("act-as", {"role": roleName}))[0] for roleName in ("role-boss:*", "product:p1", ["x"], None)], ["tier-admin:product-p1"] * 4)
    check("a guest acts in none", SocketClient(portNumber).ask("act-as", {"role": ""})["command"], "account-expected")
    check("what a role hides has no rows: sessions, then workspaces and people", [shownIn(miaClient.ask("act-as", {"role": roleName}))[2:6] for roleName in ("role-day:*", "role-night:*", "role-dim:*")],
          [[["product:p1"], LAMP_PEOPLE, ["s8"], ["s8"]], [["product:p1"], LAMP_PEOPLE, [], []], [[], [], ["s8"], ["s8"]]])
    flatClient, flatData = signIn(portNumber, "lea")
    check("where the workspaces are hidden, each person and session stands once, and names none", (shownIn(flatData)[2:5], {(rowData["group"], rowData.get("tier", "")) for listName in ("members", "links") for rowData in flatData["arguments"][listName]}),
          ([[], ["ada", "dan", *LAMP_PEOPLE], ["s1", "s2", "s8", "s9"]], {("", "")}))
    check("and no message says that it hides something", "hub-" in "".join(miaClient.frameTexts), False)
    check("who manages the people always has them, and not in the role of a product", [len(shownIn(kayFrame)[3]) for kayFrame in (kayData, kayClient.ask("act-as", {"role": "tier-admin:product-p1"}))], [len(modelData["members"]), 0])

    listRows = {}
    for listName in ("commands", "features", "lists"):
        with open(os.path.join(codeFolder, "rig-portal-%s.list" % listName), encoding="utf-8") as listStream:
            listRows[listName] = [listLine.rstrip("\n").split("\t") for listLine in listStream if listLine.strip() and not listLine.startswith("#")]
    check("each feature that a command or a list names is declared", {rowFields[-1] for rowFields in listRows["commands"] + listRows["lists"]} - {rowFields[1] for rowFields in listRows["features"]}, {"-"})
    with open(os.path.join(codeFolder, "AgentsRigPortalTool.sh"), encoding="utf-8") as toolStream:
        toolArms = {armWord for armText in re.findall(r"^\t([a-z|-]+)\)", toolStream.read(), re.M) for armWord in armText.split("|")}
    check("what the rig carries out is served, and what it does not yet stands as `later`", {commandKind: {rowFields[0].partition(":")[0] for rowFields in listRows["commands"] if rowFields[1] == commandKind and (rowFields[0].partition(":")[0] in toolArms) == (commandKind == "later")} for commandKind in ("tool", "later")},
          {"tool": {"person-request-answer"}, "later": set()})
    check("each is open to everyone, and says its title and its purpose", [rowFields for rowFields in listRows["features"] if len(rowFields) != 6 or rowFields[0] != "feature" or rowFields[2] != "everyone" or "" in rowFields], [])
    with open(scratchPath("wrong-commands.list"), "w", encoding="utf-8") as listStream:
        listStream.write("try-manage\ttool\ttier-contact\tdevice\tlook\thub sessions\n")
    wrongStart = subprocess.run([sys.executable, os.path.join(codeFolder, "AgentsRigPortalService.py"), "--listen", "127.0.0.1:0", "--path", "/api", "--commands", scratchPath("wrong-commands.list"), "--state-root", scratchPath("state-wrong"),
                                 "--model-program", scratchPath("model.sh"), "--tool-program", scratchPath("tool.sh"), "--sign-in", "word=" + scratchPath("sign-in.sh"), "--runner-program", scratchPath("runner.sh")], capture_output=True, text=True, timeout=20)
    check("a row with a word that is no feature starts no service", (wrongStart.returncode != 0, "a wrong row" in wrongStart.stderr), (True, True))

    print("-- 3b. what a role offers --")
    roleWindows = {(personWord, roleName): signIn(portNumber, personWord, roleName) for personWord, roleName in
                   (("dan", ""), ("ivy", ""), ("boss", ""), ("cal", "tier-admin:product-p1"), ("cal", "tier-client:product-p2"), ("cal", "role-support:*"), ("mia", ""), ("mia", "role-night:*"), ("mia", "role-dim:*"), ("mia", "tier-client:product-p1"), ("kay", ""), ("kay", "tier-admin:product-p1"), ("ned", ""), ("ned", "tier-admin:product-p1"))}
    def offeredIn(fieldName, offeredWord):
        return [windowKey for windowKey, (socketClient, signedData) in roleWindows.items() if offeredWord in signedData["arguments"]["user"][fieldName]]

    check("the lists of the index, in their order", {windowKey: [rowFields[0] for rowFields in listRows["lists"] if rowFields[0] not in signedData["arguments"]["user"]["lists"]] for windowKey, (socketClient, signedData) in roleWindows.items() if windowKey[0] in ("dan", "boss", "kay", "mia")},
          {("dan", ""): ["tasks"], ("boss", ""): [], ("mia", ""): ["dispatch", "tasks"], ("mia", "role-night:*"): ["sessions", "tasks"], ("mia", "role-dim:*"): ["groups", "people", "tasks"], ("mia", "tier-client:product-p1"): ["dispatch", "tasks"], ("kay", ""): [], ("kay", "tier-admin:product-p1"): ["people", "tasks"]})
    check("the owner has these lists and no other, those of the index first", roleWindows["boss", ""][1]["arguments"]["user"]["lists"], ["home", "groups", "sessions", "people", "questions", "stuck", "runs", "dispatch", "actions", "tasks", "nodes", "actions-tree"])
    check("with no tier there is no list", roleWindows["cal", "role-support:*"][1]["arguments"]["user"]["lists"], [])
    check("a pause needs the tier of the role", offeredIn("offers", "execute-action:pause"), [("ivy", ""), ("boss", ""), ("cal", "tier-admin:product-p1"), ("kay", ""), ("kay", "tier-admin:product-p1"), ("ned", "tier-admin:product-p1")])
    check("what is of the whole rig and needs an admin is not there in the role of a product", [offeredIn("offers", commandWord) for commandWord in ("tasks-read", "execute-action:launch", "person-save")], [[("ivy", ""), ("boss", ""), ("kay", "")]] * 3)
    check("a tier held for a product opens nothing of the whole rig", [windowKey for windowKey in offeredIn("offers", "account-save") if windowKey[0] == "cal"], [])
    check("a feature a role hides takes its commands with it", [[windowKey[1] for windowKey in offeredIn("offers", commandWord) if windowKey[0] == "mia"] for commandWord in ("try-manage", "knowledge-search", "dispatch-read")], [["", "role-dim:*", "tier-client:product-p1"], ["role-night:*", "role-dim:*"], ["role-night:*", "role-dim:*"]])
    check("the plan of a stop is offered where the stop is, and the closed sessions where the runs are", [offeredIn("offers", commandWord) for commandWord in ("stop-plan", "closed-read")], [offeredIn("offers", commandWord) for commandWord in ("execute-action:stop", "runs-read")])
    check("nor is a command the rig does not carry out yet", [offeredIn("offers", rowFields[0]) for rowFields in listRows["commands"] if rowFields[1] == "later" and offeredIn("offers", rowFields[0])], [])
    check("only an owner may give the tier of an owner, and an admin asks for it in vain", (offeredIn("offers", "person-save:tier-owner"), errorOf(roleWindows["ivy", ""][0].ask("person-save", {"id": "dan", "tier": "tier-owner"}))[2]), ([("boss", "")], "this needs tier-owner"))
    callCount, takenCommands = len(toolCalls()), []
    for windowKey, (socketClient, signedData) in roleWindows.items():
        for commandWord, commandKind, minimumTier in [rowFields[:3] for rowFields in listRows["commands"]]:
            if minimumTier != "-" and commandWord not in signedData["arguments"]["user"]["offers"]:
                refusalText = errorOf(socketClient.ask(commandWord.partition(":")[0], {"action": commandWord.partition(":")[2]} if ":" in commandWord else {}))[2]
                if refusalText not in ("the command is not served", "this needs " + minimumTier):
                    takenCommands.append((windowKey, commandWord, refusalText))
    check("whatever a role does not offer is refused, and the rig hears nothing of it", (takenCommands, len(toolCalls())), ([], callCount))
    calWindow, nedWindow, nedLamps, miaDay = roleWindows["cal", "tier-admin:product-p1"][0], roleWindows["ned", ""][0], roleWindows["ned", "tier-admin:product-p1"][0], signIn(portNumber, "mia", "role-day:*")[0]
    calWindow.ask("execute-action", {"action": "pause", "device": "s8"})
    check("in the role of a product the tool gets its tier and which it is", (toolInput()["person"]["tier"], toolInput()["role"], toolInput()["keywordRole"]), ("tier-admin", "product:p1", ""))
    miaDay.ask("dispatch-read")
    check("in a role by keyword that of a contact", (toolInput()["person"]["tier"], toolInput()["role"], toolInput()["keywordRole"]), ("tier-contact", "", "role:day"))
    check("a question the role shows is read there", calWindow.ask("question-read", {"question": "q3"})["command"], "management-start")
    check("a question is passed on to a person the role shows, and to no other", [calWindow.ask("question-pass", {"question": "q3", "person": personName})["arguments"].get("detail") for personName in ("kay", "dan", "nobody")], [None, "no such person", "no such person"])
    writeJson("nodes.json", {"command": "part-result", "arguments": {"nodes": [{"id": "hall", "edges": [{"name": "Kept by", "person": "kay"}, {"name": "Kept by", "person": "dan"}, {"name": "Mended in", "session": "s8"}, {"name": "Mended in", "session": "s9"},
                                                                                                        {"name": "Of", "group": "product:p1"}, {"name": "Of", "group": "product:p2"}, {"name": "Fed by", "node": "mains"}]}, {"id": "mains"}]}})
    check("an edge of a part leads to what the role shows, and no other is sent", [[list(edgeData.values())[1] for edgeData in nodeData.get("edges", [])] for nodeData in calWindow.ask("part-call", {"part": "lamps", "call": "known"})["arguments"]["nodes"]],
          [["kay", "s8", "product:p1", "mains"], []])
    check("the card of a product has the numbers of the lists of the role, and no other", [roleWindows[windowKey][0].ask("product-read", {"group": "product:p1"})["arguments"].get("counts") for windowKey in (("cal", "tier-admin:product-p1"), ("mia", "tier-client:product-p1"), ("mia", "role-night:*"))],
          [{"dispatch": [], "sessions": 2, "stuck": 1}, {"sessions": 2, "stuck": 1}, {"dispatch": [], "stuck": 1}])
    check("and its people where the role has the list of the people", [roleWindows[windowKey][0].ask("product-read", {"group": "product:p1"})["arguments"].get("people") for windowKey in (("cal", "tier-admin:product-p1"), ("kay", "tier-admin:product-p1"))], [[{"account": "cal"}], []])
    scheduleParts = {windowKey: roleWindows[windowKey][0].ask("schedule-read", {})["arguments"] for windowKey in (("boss", ""), ("mia", ""), ("mia", "role-dim:*"))}
    check("who may set a flag is told of everyone away, and who set it", (scheduleParts["boss", ""].get("flags"), scheduleParts["boss", ""].get("away")), ([{"name": "overtime", "by": "boss"}], [{"member": "cal", "by": "boss"}, {"member": "nobody-shown", "by": "boss"}]))
    check("anyone else is told only of those the role shows, and never who set a flag", [(scheduleData.get("flags"), scheduleData.get("away")) for scheduleData in (scheduleParts["mia", ""], scheduleParts["mia", "role-dim:*"])], [([{"name": "overtime", "by": ""}], [{"member": "cal", "by": ""}]), ([{"name": "overtime", "by": ""}], [])])
    callCount = len(toolCalls())
    check("a product the role does not show is none there", errorOf(calWindow.ask("product-read", {"group": "product:p2"}))[2], "no such group")
    check("a question of another product is no question there", [errorOf(calWindow.ask(commandName, {"question": "q4"}))[2] for commandName in ("question-read", "question-answer")], ["no such question"] * 2)
    check("a session of another product is no session there", errorOf(calWindow.ask("execute-action", {"action": "pause", "device": "s9"}))[2], "no such device")
    check("in the role for the whole rig a higher tier of a product counts for nothing", errorOf(nedWindow.ask("execute-action", {"action": "pause", "device": "s8"}))[2], "this needs tier-admin")
    leeClient = signIn(portNumber, "lee")[0]
    check("and a lower one counts for what is of it, also where the workspaces are hidden", [errorOf(socketClient.ask("execute-action", {"action": "pause", "device": "s8"}))[2] for socketClient in (leeClient, flatClient)], ["this needs tier-admin"] * 2)
    check("none of these reached the tool", len(toolCalls()), callCount)
    leeClient.ask("execute-action", {"action": "pause", "device": "s9"})
    check("elsewhere the tier of the team counts", (len(toolCalls()), toolInput()["person"]["tier"]), (callCount + 1, "tier-admin"))
    nedLamps.webSocket.sendText(json.dumps(frameOf(900, "question-words", {"query": "lamp"})))
    nedLamps.ask("act-as", {"role": ""})
    lateFrame = nedLamps.readFrame(8)
    check("an answer to what was asked in the role before is not sent", (lateFrame["sequence"], errorOf(lateFrame)), (900, ("notify-error", "question-words", "the role was changed")))

    print("-- 3c. changes, for each role apart --")
    changedWindows = {windowKey: signIn(portNumber, *windowKey)[0] for windowKey in (("cal", "tier-admin:product-p1"), ("cal", "tier-client:product-p2"), ("mia", "role-night:*"), ("mia", "role-dim:*"), ("kay", "tier-admin:product-p1"))}
    for socketClient in changedWindows.values():
        socketClient.readNotices(1)
    modelData["links"].append({"device": "s7", "group": "product:p2", "name": "Session 7"})
    modelData["status"][2]["version"] = "2"
    modelData["inbox"][3]["desc"] = "changed"
    modelData["members"].append({"account": "olga", "group": "product:p1", "tier": "tier-client"})
    writeJson("model.json", modelData)
    check("each is told what its role shows", {windowKey: commandsOf(socketClient.readNotices(8)) for windowKey, socketClient in changedWindows.items()},
          {("cal", "tier-admin:product-p1"): ["notify-member-add", "notify-status"], ("cal", "tier-client:product-p2"): ["notify-inbox", "notify-link-add"], ("mia", "role-night:*"): ["notify-member-add"], ("mia", "role-dim:*"): ["notify-status"], ("kay", "tier-admin:product-p1"): ["notify-status"]})
    check("and nothing it was ever sent names what it does not show", {windowKey: [foreignWord for foreignWord in foreignWords if json.dumps(foreignWord) in "".join(changedWindows[windowKey].frameTexts)] for windowKey, foreignWords in
                                                                       {("cal", "tier-admin:product-p1"): ("s9", "s7", "q4", "g1", "ada"), ("cal", "tier-client:product-p2"): ("s8", "q3", "mia", "olga", "g1"), ("mia", "role-night:*"): ("s8", "s9", "g1"), ("mia", "role-dim:*"): ("olga", "kay", "g1"), ("kay", "tier-admin:product-p1"): ("mia", "olga", "s9", "g1")}.items()},
          dict.fromkeys(changedWindows, []))
    takenRow = modelData["members"].pop(3)
    writeJson("model.json", modelData)
    lostNotices = changedWindows["cal", "tier-client:product-p2"].readNotices(8)
    check("a role that is lost gives the first one: the sets come before the person", (lostNotices[-1]["command"], [lostNotices[-1]["arguments"].get("user", {}).get(fieldName) for fieldName in ("role", "type")], [noticeData["arguments"]["groups"][0]["id"] for noticeData in lostNotices if noticeData["command"] == "notify-groups"]), ("notify-user", ["tier-admin:product-p1", "tier-admin"], ["product:p1"]))
    changedWindows["cal", "tier-admin:product-p1"].readNotices(1)
    modelData["members"].insert(3, takenRow)
    writeJson("model.json", modelData)
    check("one that comes is told, and the role stays", [([roleData["id"] for roleData in noticeData["arguments"]["user"]["roles"]], noticeData["arguments"]["user"]["role"]) for noticeData in changedWindows["cal", "tier-admin:product-p1"].readNotices(8) if noticeData["command"] == "notify-user"], [(["tier-admin:product-p1", "tier-client:product-p2", "role-support:*"], "tier-admin:product-p1")])

    print("-- 4. changes --")
    for socketClient in (adaClient, danClient, bossClient):
        socketClient.readNotices(1)
    check("no change, no notification", adaClient.readNotices(5), [])
    modelData["links"].append({"device": "s3", "group": "g1", "name": "Session 3"})
    modelData["status"][0]["version"] = "2"
    writeJson("model.json", modelData)
    adaNotices = adaClient.readNotices(8)
    check("a new device and a new status, each alone", (commandsOf(adaNotices), {noticeData["sequence"] for noticeData in adaNotices}), (["notify-link-add", "notify-status"], {0}))
    check("the other group is told nothing", danClient.readNotices(1), [])
    modelData["notices"] = [{"id": "team-disabled"}]
    writeJson("model.json", modelData)
    check("a notice of the rig goes to everyone signed in", [[(noticeData["command"], noticeData["arguments"]) for noticeData in socketClient.readNotices(8)] for socketClient in (adaClient, danClient)], [[("notify-notices", {"notices": [{"id": "team-disabled"}]})]] * 2)
    check("and to who signs in while it stands", signIn(portNumber, "dan")[1]["arguments"]["notices"], [{"id": "team-disabled"}])
    modelData["members"] = [memberData for memberData in modelData["members"] if memberData["account"] != "ada"]
    writeJson("model.json", modelData)
    check("a person taken out of a group loses all of it", commandsOf(adaClient.readNotices(8)), ["notify-groups", "notify-link-del", "notify-link-del", "notify-member-del"])
    check("and the devices are out of reach at once", errorOf(adaClient.ask("try-manage", {"device": "s1"}))[2], "no such device")
    os.rename(scratchPath("model.json"), scratchPath("model.away"))
    check("a model that is not read is said once, and the old one stays", [errorOf(noticeData)[:2] for noticeData in danClient.readNotices(8)], [("notify-error", "model")])
    os.rename(scratchPath("model.away"), scratchPath("model.json"))
    check("and so is its return", [errorOf(noticeData)[2] for noticeData in danClient.readNotices(8)], ["read again"])

    print("-- 5. sessions --")
    danToken = danData["arguments"]["session"]
    with open(scratchPath("state/sessions.json"), encoding="utf-8") as sessionStream:
        check("the file holds no token, and is the service’s alone", (danToken in sessionStream.read(), oct(os.stat(scratchPath("state/sessions.json")).st_mode & 0o777)), (False, "0o600"))
    serviceProcess.send_signal(signal.SIGTERM)
    serviceProcess.wait()
    serviceProcess, portNumber = startService()
    danClient = SocketClient(portNumber)
    check("a session outlives a restart", danClient.ask("restore-session", {"session": danToken})["command"], "session-data")
    open(scratchPath("sign-in.broken"), "w").close()
    check("a sign-in program that broke is an error", errorOf(SocketClient(portNumber).ask("restore-session", {"session": danToken}))[2], "the rig could not answer")
    os.unlink(scratchPath("sign-in.broken"))
    check("and it ended nobody’s session", SocketClient(portNumber).ask("restore-session", {"session": danToken})["command"], "session-data")
    secondClient = SocketClient(portNumber)
    secondClient.ask("restore-session", {"session": danToken})
    check("signing out answers once", (secondClient.ask("invalidate-session")["command"], secondClient.readNotices(1)), ("account-expected", []))
    check("and signs out every window of the session", commandsOf(danClient.readNotices(3)), ["account-expected"])
    check("a session that ended restores nothing", danClient.ask("restore-session", {"session": danToken})["command"], "account-expected")
    danClient, danData = signIn(portNumber, "dan")
    os.unlink(scratchPath("person-dan.json"))
    check("a revoked person is refused at the next restore", SocketClient(portNumber).ask("restore-session", {"session": danData["arguments"]["session"]})["command"], "account-expected")
    check("and the open window is signed out", commandsOf(danClient.readNotices(3)), ["account-expected"])
    ## a person is looked at each minute, so this case has a service that looks each second
    serviceProcess.kill()
    serviceProcess.wait()
    serviceProcess, portNumber = startService(MDAT_RIG_PORTAL_CHECK_SECONDS="1")
    writeJson("person-dan.json", {"account": "dan", "name": "Dan", "email": "dan@example.org", "tier": "tier-contact"})
    danClient, danData = signIn(portNumber, "dan")
    secondClient = SocketClient(portNumber)
    secondClient.ask("restore-session", {"session": danData["arguments"]["session"]})
    writeJson("person-dan.json", {"account": "dan", "name": "Daniel", "email": "dan@example.org", "tier": "tier-contact"})
    check("a changed person is told to every window of the session", [[noticeData["arguments"]["user"]["name"] for noticeData in socketClient.readNotices(8) if noticeData["command"] == "notify-user"] for socketClient in (danClient, secondClient)], [["Daniel"]] * 2)
    os.unlink(scratchPath("person-dan.json"))
    serviceProcess.kill()
    serviceProcess.wait()
    os.makedirs(scratchPath("ws/.local/agents"))
    serviceProcess, portNumber = startService(MMDAPP=scratchPath("ws"))

    print("-- 5a. a right that is taken away --")
    leaClient = signIn(portNumber, "lea")[0]
    check("an admin reads the tasks", leaClient.ask("tasks-read")["command"] == "notify-error" and errorOf(leaClient.ask("tasks-read"))[2] == "this needs tier-admin", False)
    writeJson("person-lea.json", {"account": "lea", "name": "Lea", "email": "lea@example.org", "tier": "tier-client"})
    with open(scratchPath("ws/.local/agents/contacts-index.wanted"), "w", encoding="utf-8"):
        pass
    check("the very next call after the write is refused", errorOf(leaClient.ask("tasks-read"))[2], "this needs tier-admin")
    check("and the window is told", [noticeData["arguments"]["user"]["type"] for noticeData in leaClient.readNotices(1) if noticeData["command"] == "notify-user"], ["tier-client"])
    writeJson("person-lea.json", {"account": "lea", "name": "Lea", "email": "lea@example.org", "tier": "tier-admin"})
    check("with no write in between nobody is asked again", errorOf(leaClient.ask("tasks-read"))[2], "this needs tier-admin")
    os.unlink(scratchPath("person-lea.json"))
    with open(scratchPath("ws/.local/agents/contacts-index.wanted"), "w", encoding="utf-8"):
        pass
    check("a person who was removed is signed out by the next call", leaClient.ask("tasks-read")["command"], "account-expected")

    print("-- 6. the HTTPS wrapper --")
    statusCode, headerMap, answerText = request(portNumber, "POST", serialRows=[(1, frameOf(7, "sign-in-verify", {"provider": "word", "word": "boss"}))])
    sessionName = headerMap["x-portal-session"]
    check("a first post opens a session", (statusCode, json.loads(answerText), len(sessionName)), (200, {"received": 1, "missing": []}, 64))
    check("the cookie is out of reach of scripts and of other sites", all(flagText in headerMap["set-cookie"] for flagText in ("HttpOnly", "Secure", "SameSite=Lax")), True)
    pollStatus, pollRows = poll(portNumber, sessionName, 0)
    socketData = signIn(portNumber, "boss")[1]
    for frameData in (pollRows[0]["frame"], socketData):
        for fieldName in ("session", "expire"):
            frameData["arguments"].pop(fieldName)
    check("the reply is the one the socket gives", (pollRows[0]["serial"], pollRows[0]["frame"]), (1, dict(socketData, sequence=7)))
    check("frames nobody confirmed are answered again", [rowData["serial"] for rowData in poll(portNumber, sessionName, 0)[1]], [1])
    startMoment = time.time()
    check("a poll with nothing to say ends at its wait: 204", (poll(portNumber, sessionName, 1, 2)[0], time.time() - startMoment >= 2), (204, True))
    pollResults = []
    pollThread = threading.Thread(target=lambda: pollResults.append((poll(portNumber, sessionName, 1, 20), time.time())))
    pollThread.start()
    time.sleep(1)
    startMoment = time.time()
    callCount = len(toolCalls())
    sessionHeader = {"X-Portal-Session": sessionName}
    request(portNumber, "POST", sessionHeader, [(2, frameOf(8, "account-save", {"name": "y"}))])
    check("a post goes through beside a waiting poll", time.time() - startMoment < 5, True)
    pollThread.join()
    check("and the poll brings its answer", (pollResults[0][0][1][0]["frame"]["sequence"], pollResults[0][1] - startMoment < 5), (8, True))
    check("a post sent again is answered the same", json.loads(request(portNumber, "POST", sessionHeader, [(2, frameOf(8, "account-save", {"name": "y"}))])[2]), {"received": 2, "missing": []})
    check("and is not run again", len(toolCalls()) - callCount, 1)
    check("a post that came too early says what is missing", json.loads(request(portNumber, "POST", sessionHeader, [(5, frameOf(11, "run-c"))])[2]), {"received": 2, "missing": [3, 4]})
    check("and is run once the rest is there", json.loads(request(portNumber, "POST", sessionHeader, [(3, frameOf(9, "run-a")), (4, frameOf(10, "run-b"))])[2]), {"received": 5, "missing": []})
    check("in the order of the serials", [rowData["frame"]["sequence"] for rowData in poll(portNumber, sessionName, 2)[1]], [9, 10, 11])
    check("the cookie names the session as well", request(portNumber, "GET", {"Cookie": "portal-session=" + sessionName, "X-Portal-After": "2"})[0], 200)
    check("the address does not", request(portNumber, "GET", requestPath="/api?portal-session=" + sessionName)[0], 400)
    check("a wrong line is 400", request(portNumber, "POST", sessionHeader, bodyText='{"serial":0,"frame":{}}')[0], 400)
    check("another site is refused: post, poll and socket",
          [request(portNumber, methodName, dict(sessionHeader, Origin="https://evil.example", **extraHeaders), bodyText=bodyText)[0]
           for methodName, extraHeaders, bodyText in (("POST", {}, ""), ("GET", {}, None), ("GET", {"Upgrade": "websocket", "Connection": "Upgrade", "Sec-WebSocket-Version": "13", "Sec-WebSocket-Key": "eA=="}, None))],
          [403, 403, 403])
    check("the origin of the rig is not", request(portNumber, "POST", dict(sessionHeader, Origin="https://rig.example"), [])[0], 200)
    bossToken = signIn(portNumber, "boss")[1]["arguments"]["session"]
    statusCode, headerMap, _ = request(portNumber, "POST", {"X-Portal-Keep": "week"}, bodyText=bossToken)
    check("a kept token goes into a cookie no script reads, for a week", (statusCode, headerMap["set-cookie"]), (204, "portal-token=%s; Path=/api; HttpOnly; Secure; SameSite=Strict; Max-Age=604800" % bossToken))
    keptName = request(portNumber, "POST", {"Cookie": "portal-token=" + bossToken}, [(1, frameOf(1, "restore-session"))])[1]["x-portal-session"]
    check("and restores the session with none named", poll(portNumber, keptName, 0)[1][0]["frame"]["command"], "session-data")
    check("a text that is no token is not kept", request(portNumber, "POST", {"X-Portal-Keep": "week"}, bodyText="x; Domain=evil")[0], 400)
    check("another site cannot set it", request(portNumber, "POST", {"X-Portal-Keep": "week", "Origin": "https://evil.example"}, bodyText=bossToken)[0], 403)
    check("another path is 404", request(portNumber, "GET", requestPath="/etc/passwd")[0], 404)
    request(portNumber, "POST", dict(sessionHeader, **{"X-Portal-Close": "1"}), [])
    check("a closed session is gone: 410", (poll(portNumber, sessionName, 0)[0], request(portNumber, "POST", sessionHeader, [])[0]), (410, 410))

    print("-- 7. how long an HTTP session lives --")
    serviceProcess.send_signal(signal.SIGTERM)
    serviceProcess.wait()
    serviceProcess, portNumber = startService(guestSeconds="2")
    guestName = request(portNumber, "POST", serialRows=[])[1]["x-portal-session"]
    memberName = request(portNumber, "POST", serialRows=[(1, frameOf(1, "sign-in-verify", {"provider": "word", "word": "boss"}))])[1]["x-portal-session"]
    time.sleep(5)
    check("a silent guest is ended", poll(portNumber, guestName, 0, 0)[0], 410)
    check("a person who signed in is not", poll(portNumber, memberName, 0, 0)[0], 200)
    request(portNumber, "POST", {"X-Portal-Session": memberName}, [(2, frameOf(2, "restore-session"))])
    for guestNumber in range(260):
        guestStatus = request(portNumber, "POST", serialRows=[])[0]
    check("a flood of guests locks nobody out", (guestStatus, poll(portNumber, memberName, 0, 0)[0]), (200, 200))

    print("-- 8. the lines of tasks, when the service starts --")
    for caseText, extraSettings, wantCall in (("the lines are settled and tasks ended 30 days ago removed", {}, "--tasks-remove 720"),
                                              ("the age is a setting", {"MDAT_RIG_PORTAL_TASK_HOURS": "48"}, "--tasks-remove 48"),
                                              ("with 0 nothing is removed, and the lines are settled", {"MDAT_RIG_PORTAL_TASK_HOURS": "0"}, "--lines-settle"),
                                              ("a runner that refuses is asked", {"MDAT_RIG_PORTAL_TASK_HOURS": "9"}, "--tasks-remove 9")):
        serviceProcess.kill()
        serviceProcess.wait()
        open(scratchPath("runner.log"), "w").close()
        serviceProcess, portNumber = startService(**extraSettings)
        for waitTurn in range(100):
            with open(scratchPath("runner.log"), encoding="utf-8") as runnerStream:
                runnerCalls = runnerStream.read().splitlines()
            if runnerCalls:
                break
            time.sleep(0.1)
        check(caseText, runnerCalls, [wantCall])
    check("and the service goes on", request(portNumber, "POST", serialRows=[])[0], 200)

    print("-- 9. tasks --")
    def writeTasks(*taskRows, nextTask=None):
        writeJson("tasks.json", {"command": "task-items", "arguments": {"lines": [{"name": "build"}], "tasks": [{"id": taskName, "state": stateName} for taskName, stateName in taskRows], "next": nextTask}})

    def writeOutput(startPosition, pieceText, isMore):
        writeJson("output-%d.json" % startPosition, {"command": "task-text", "arguments": {"task": "t1", "position": startPosition, "text": pieceText, "next": startPosition + len(pieceText), "isMore": isMore}})

    def textsOf(frameList):
        return [frameData["arguments"]["text"] for frameData in frameList if frameData["command"] == "notify-task-text"]

    writeJson("person-dan.json", {"account": "dan", "name": "Dan", "email": "dan@example.org", "tier": "tier-contact"})
    writeJson("person-ada.json", {"account": "ada", "name": "Ada", "email": "ada@example.org", "tier": "tier-admin"})
    writeTasks(("t1", "running"), ("t2", "waiting"), ("t3", "done"))
    danClient, adaClient, twinClient, bossClient = [signIn(portNumber, personWord)[0] for personWord in ("dan", "ada", "ada", "boss")]
    check("tasks are for tier-admin of the team", [errorOf(danClient.ask(commandName, {"task": "t1", "position": 0}))[2] for commandName in ("tasks-read", "task-output")], ["this needs tier-admin"] * 2)
    check("a stop is for tier-admin too, and so are the start and the stop of a session", [errorOf(danClient.ask(commandName, commandArguments))[2] for commandName, commandArguments in (("task-stop", {"task": "t1"}), ("execute-action", {"action": "launch"}), ("execute-action", {"action": "stop", "device": "s2"}))], ["this needs tier-admin"] * 3)
    check("who may stop reaches the tool", (adaClient.ask("task-stop", {"task": "t1"})["command"], toolCalls()[-1].split(" ")[0]), ("management-start", "task-stop"))
    check("a read gives the lines and the tasks", [len(adaClient.ask("tasks-read")["arguments"][listName]) for listName in ("lines", "tasks")], [1, 3])
    twinClient.ask("tasks-read")
    for socketClient in (adaClient, twinClient, danClient, bossClient):
        socketClient.readNotices(1)
    check("no change of a task, no notification", adaClient.readNotices(5), [])
    writeTasks(("t1", "running"), ("t2", "running"))
    adaNotices, twinNotices = adaClient.readNotices(8), twinClient.readNotices(8)
    check("a change is pushed: the changed task and the one that went", [noticeData["arguments"] for noticeData in adaNotices], [{"lines": [{"name": "build"}], "tasks": [{"id": "t2", "state": "running"}], "gone": ["t3"]}])
    check("to each window that read them", twinNotices, adaNotices)
    check("the rig is asked for those a window shows as open", json.loads([toolCall for toolCall in toolCalls() if toolCall.startswith("tasks-read ")][-1].partition(" ")[2])["arguments"], {"tasks": "t1 t2"})
    ## t2 ended and leaves the newest, t1 is further down the list and t0 never was in it
    writeTasks(("t2", "done"), ("t4", "running"), ("t5", "running"), nextTask="t4")
    check("a task that ends further down the list is told", [noticeData["arguments"]["tasks"] for noticeData in adaClient.readNotices(8)][:1], [[{"id": "t2", "state": "done"}, {"id": "t4", "state": "running"}, {"id": "t5", "state": "running"}]])
    writeTasks(("t4", "running"), ("t5", "running"), nextTask="t4")
    check("and one that only moves out of the newest is not gone", adaClient.readNotices(5), [])
    writeJson("tasks-older.json", {"command": "task-items", "arguments": {"lines": [{"name": "build"}], "tasks": [{"id": "t3", "state": "done"}], "next": None}})
    check("older ones are read", adaClient.ask("tasks-read", {"before": "t4"})["arguments"]["tasks"], [{"id": "t3", "state": "done"}])
    writeTasks(("t4", "running"), ("t5", "done"), nextTask="t4")
    check("a read of older ones leaves what is followed", [noticeData["arguments"] for noticeData in adaClient.readNotices(8)], [{"lines": [{"name": "build"}], "tasks": [{"id": "t5", "state": "done"}], "gone": []}])
    twinClient.readNotices(1)
    writeTasks(("t1", "running"), ("t2", "running"))
    adaClient.readNotices(8)
    twinClient.readNotices(8)
    check("and to nobody else", (danClient.readNotices(1), bossClient.readNotices(1)), ([], []))
    writeOutput(0, "one ", True)
    writeOutput(4, "", True)
    check("an output is read from a position", adaClient.ask("task-output", {"task": "t1", "position": 0})["arguments"]["text"], "one ")
    twinClient.ask("task-output", {"task": "t1", "position": 0})
    check("where nothing new is written, nothing is pushed", textsOf(adaClient.readNotices(5)), [])
    ## the last piece first, so each piece is there when the one before it was read
    writeOutput(14, "end", False)
    writeOutput(8, "three ", True)
    writeOutput(4, "two ", True)
    adaTexts, twinTexts = textsOf(adaClient.readNotices(8)), textsOf(twinClient.readNotices(8))
    check("the rest is pushed in order, to its end", adaTexts, ["two ", "three ", "end"])
    check("two windows show the same", twinTexts, adaTexts)
    check("and one read serves both", len([callLine for callLine in toolCalls() if '"position": 14' in callLine]), 1)
    callCount = len([callLine for callLine in toolCalls() if callLine.startswith("task-output")])
    time.sleep(5)
    check("an ended output is read no more", len([callLine for callLine in toolCalls() if callLine.startswith("task-output")]), callCount)
    writeOutput(14, "", True)
    adaClient.webSocket.close()
    adaClient = signIn(portNumber, "ada")[0]
    adaClient.ask("task-output", {"task": "t1", "position": 8})
    writeOutput(14, "late", False)
    check("one that comes again goes on from its position", textsOf(adaClient.readNotices(8)), ["late"])
    writeOutput(14, "", True)
    adaClient.ask("task-output", {"task": "t1", "position": 14})
    check("an ask for no task is refused", errorOf(adaClient.ask("task-output", {"position": 99}))[2], "no such task")
    writeOutput(14, "late", False)
    check("and ends the following", textsOf(adaClient.readNotices(5)), [])
    writeOutput(14, "", True)
    adaClient.ask("task-output", {"task": "t1", "position": 14})
    os.remove(scratchPath("output-14.json"))
    check("a task that is removed ends its output", [noticeData["arguments"] for noticeData in adaClient.readNotices(6) if noticeData["command"] == "notify-task-text"], [{"task": "t1", "position": 14, "text": "", "next": 14, "isMore": False}])
    adaClient.ask("tasks-read")
    writeOutput(14, "", True)
    adaClient.ask("task-output", {"task": "t1", "position": 14})
    writeJson("person-ada.json", {"account": "ada", "name": "Ada", "email": "ada@example.org", "tier": "tier-contact"})
    adaClient.ask("restore-session", {"session": signIn(portNumber, "ada")[1]["arguments"]["session"]})
    adaClient.readNotices(1)
    kayClient = signIn(portNumber, "kay")[0]
    kayClient.ask("tasks-read")
    kayClient.ask("task-output", {"task": "t1", "position": 14})
    kayClient.ask("act-as", {"role": "tier-admin:product-p1"})
    kayClient.readNotices(1)
    writeOutput(14, "secret", False)
    writeTasks(("t9", "running"))
    check("a person whose tier went down is told nothing more, nor is a window that acts for a product", [[frameData["command"] for frameData in socketClient.readNotices(6) if "task" in frameData["command"]] for socketClient in (adaClient, kayClient)], [[], []])

    print("-- 10. a stranger asks for access --")
    def requestsOf(signedData):
        return [actionData for actionData in signedData["arguments"]["inbox"] if actionData.get("kind") == "access"]

    guestClient = SocketClient(portNumber)
    check("with no address proved nothing is asked", errorOf(guestClient.ask("access-request")), ("notify-error", "access-request", "no address is proved on this connection"))
    check("a refused sign-in says the address it proved", signIn(portNumber, "Eve@example.org")[1]["arguments"].get("who"), "Eve@example.org")
    eveClient = signIn(portNumber, "Eve@example.org")[0]
    bossClient, ivyClient, danClient = [signIn(portNumber, personWord)[0] for personWord in ("boss", "ivy", "dan")]
    check("a note that is no text or too long is refused", [errorOf(eveClient.ask("access-request", {"note": wrongNote}))[2] for wrongNote in (7, "x" * 501)], ["a note is a text of at most 500 characters"] * 2)
    for socketClient in (bossClient, ivyClient, danClient):
        socketClient.readNotices(1)
    check("the stranger is told that it was taken, and no more", eveClient.ask("access-request", {"note": " I mend\nthe lamps "})["arguments"], {"command": "access-request"})
    bossInbox, ivyInbox, danNotices = [[rowData for noticeData in socketClient.readNotices(8) if noticeData["command"] == "notify-inbox" for rowData in noticeData["arguments"]["inbox"] if rowData.get("kind") != "project"] for socketClient in (bossClient, ivyClient, danClient)]
    check("an owner and an admin get it at once, nobody else", ([rowData.get("name") for rowData in bossInbox], [rowData.get("name") for rowData in ivyInbox], danNotices), (["eve@example.org"], ["eve@example.org"], []))
    check("it says what was written, and the way of the proof", [[rowData.get(fieldName) for fieldName in ("kind", "note", "text", "account")] for rowData in bossInbox], [["access", "word", "I mend\nthe lamps", "boss"]])
    eveClient.ask("access-request", {"note": "again"})
    check("the same address asks once", [rowData["text"] for rowData in requestsOf(signIn(portNumber, "boss")[1])], ["I mend\nthe lamps"])
    serviceProcess.kill()
    serviceProcess.wait()
    serviceProcess, portNumber = startService()
    bossClient, bossData = signIn(portNumber, "boss")
    check("a request outlives the service", [rowData["name"] for rowData in requestsOf(bossData)], ["eve@example.org"])
    check("to dismiss one takes tier-admin", errorOf(signIn(portNumber, "dan")[0].ask("access-request-drop", {"address": "eve@example.org"}))[2], "this needs tier-admin")
    check("and one that is there", errorOf(bossClient.ask("access-request-drop", {"address": ["x"]}))[2], "no such request")
    check("a dismissed one leaves the inbox", (bossClient.ask("access-request-drop", {"address": "eve@example.org"})["command"], requestsOf(signIn(portNumber, "boss")[1])), ("command-done", []))
    check("the tool is told of it for the log", (toolCalls()[-1].split(" ", 1)[0], json.loads(toolCalls()[-1].split(" ", 1)[1])["person"].get("account"), json.loads(toolCalls()[-1].split(" ", 1)[1])["arguments"]), ("access-request-drop", "boss", {"address": "eve@example.org"}))
    eveClient = signIn(portNumber, "eve@example.org")[0]
    check("asked again it stays dismissed, and the stranger is not told", (eveClient.ask("access-request")["command"], requestsOf(signIn(portNumber, "boss")[1])), ("command-done", []))
    signIn(portNumber, "fay@example.org")[0].ask("access-request")
    check("a request with no note is taken", [rowData["name"] for rowData in requestsOf(signIn(portNumber, "boss")[1])], ["fay@example.org"])
    ## the news of the request itself is read first, so the next one is of its end
    bossClient.readNotices(8)
    writeJson("model.json", dict(modelData, addresses=[{"address": "Fay@example.org"}]))
    bossClient.readNotices(8)
    lastData = signIn(portNumber, "boss")[1]
    check("it leaves once a contact has the address, and nobody is sent the addresses", (requestsOf(lastData), "addresses" in lastData["arguments"]), ([], False))
    with open(scratchPath("state/access-requests.json"), encoding="utf-8") as requestStream:
        requestRows = {"g%d@example.org" % rowNumber: {"provider": "word", "note": "", "since": "2026-12-26T10:00:00Z"} for rowNumber in range(200)}
        check("who dismissed one is kept", json.load(requestStream)["eve@example.org"].get("by"), "boss")
    serviceProcess.kill()
    serviceProcess.wait()
    writeJson("state/access-requests.json", requestRows)
    serviceProcess, portNumber = startService()
    check("the open requests are bounded", errorOf(signIn(portNumber, "hal@example.org")[0].ask("access-request"))[2], "the rig takes no more requests now")

    print("-- 11. an act that the admins decide together --")
    def requestsFor(accountName, roleName=""):
        signedData = signIn(portNumber, accountName, roleName)[1]["arguments"]
        return [[rowData[fieldName] for fieldName in ("name", "note", "action", "state", "answer")] for rowData in signedData["inbox"] if rowData.get("kind") == "person-request"]

    def requestId(accountName="ivy"):
        return [rowData["id"] for rowData in signIn(portNumber, accountName)[1]["arguments"]["inbox"] if rowData.get("kind") == "person-request"][-1]

    def lastInput():
        return json.loads(toolCalls()[-1].split(" ", 1)[1])

    ivyClient, kayClient, bossClient, danClient = [signIn(portNumber, personWord)[0] for personWord in ("ivy", "kay", "boss", "dan")]
    kayClient.readNotices(1)
    askedFrame = ivyClient.ask("person-drop", {"id": "p9"})
    check("the asker is told that it waits, and counts as the first yes", (askedFrame["command"], askedFrame["arguments"], lastInput().get("answers")), ("person-request", {"state": "open"}, "ivy=yes"))
    check("the other admins get it at once", [rowData.get("name") for noticeData in kayClient.readNotices(8) if noticeData["command"] == "notify-inbox" for rowData in noticeData["arguments"]["inbox"] if rowData["kind"] == "person-request"], ["p9"])
    check("it stands with every admin and owner, each with the own answer, and with nobody else", [requestsFor(accountName) for accountName in ("ivy", "kay", "boss", "dan")], [[["p9", "ivy", "person-drop", "open", "yes"]], [["p9", "ivy", "person-drop", "open", ""]], [["p9", "ivy", "person-drop", "open", ""]], []])
    check("nor with an admin who acts for one product", requestsFor("kay", "tier-admin:product-p1"), [])
    check("to answer takes tier-admin", errorOf(danClient.ask("person-request-answer", {"request": requestId(), "answer": "yes"}))[2], "this needs tier-admin")
    check("a request that is not there and a word that is no answer are refused", [errorOf(kayClient.ask("person-request-answer", requestArguments))[2] for requestArguments in ({"request": "person-request:0", "answer": "yes"}, {"request": ["x"], "answer": "yes"}, {"request": requestId(), "answer": "yes olga=yes"})], ["no such request"] * 2 + ["the answer is yes or no"])
    kayClient.ask("person-request-answer", {"request": requestId(), "answer": "no"})
    check("the act is asked for again as the asker’s, with every answer and the stamp", [lastInput()["person"]["account"], lastInput()["arguments"], lastInput()["answers"], lastInput()["stamp"]], ["ivy", {"id": "p9"}, "ivy=yes kay=no", "7"])
    check("and who answers stands beside it, for the log", lastInput().get("actor"), {"account": "kay", "role": "team"})
    kayClient.ask("person-drop", {"id": "p9"})
    check("who asks for the same joins it, and the last word of a person counts", (lastInput()["answers"], len(requestsFor("boss"))), ("ivy=yes kay=yes", 1))
    serviceProcess.kill()
    serviceProcess.wait()
    serviceProcess, portNumber = startService()
    ivyClient, kayClient, bossClient = [signIn(portNumber, personWord)[0] for personWord in ("ivy", "kay", "boss")]
    check("it outlives the service", requestsFor("kay"), [["p9", "ivy", "person-drop", "open", "yes"]])
    check("nobody else takes it back", errorOf(kayClient.ask("person-request-drop", {"request": requestId()}))[2], "no such request")
    openRequest, callCount = requestId(), len(toolCalls())
    twinClient, answerFrames = signIn(portNumber, "boss")[0], []
    answerThreads = [threading.Thread(target=lambda socketClient=socketClient: answerFrames.append(socketClient.ask("person-request-answer", {"request": openRequest, "answer": "yes"}))) for socketClient in (bossClient, twinClient)]
    for answerThread in answerThreads:
        answerThread.start()
    for answerThread in answerThreads:
        answerThread.join()
    check("two answers at the same moment do it once", (sorted(frameData["command"] for frameData in answerFrames), len(toolCalls()) - callCount), (["command-done", "notify-error"], 1))
    callCount = len(toolCalls())
    check("what is closed stays with the asker alone, until the asker drops it", (requestsFor("ivy"), requestsFor("kay"), ivyClient.ask("person-request-drop", {"request": openRequest})["command"], requestsFor("ivy")), ([["p9", "ivy", "person-drop", "agreed", "yes"]], [], "command-done", []))
    ivyClient.ask("person-drop", {"id": "p8"})
    ivyClient.ask("person-request-drop", {"request": requestId()})
    check("the log is told of one that is taken back, and not of what was closed", ([toolCall.split(" ", 1)[0] for toolCall in toolCalls()[callCount:]], lastInput()["arguments"], requestsFor("ivy")), (["person-drop", "person-request-drop"], {"id": "p8"}, []))
    ivyClient.ask("person-save", {"id": "", "name": "Eve"})
    check("a refusal closes it, and the asker sees it", (bossClient.ask("person-request-answer", {"request": requestId(), "answer": "no"})["arguments"], requestsFor("boss"), requestsFor("ivy")), ({"state": "refused"}, [], [["Eve", "ivy", "person-save", "refused", "yes"]]))
    ivyClient.ask("person-save", {"id": "", "name": "broken-one"})
    check("one that can no longer be done is closed with the reason", (errorOf(bossClient.ask("person-request-answer", {"request": requestId(), "answer": "yes"}))[2], requestsFor("boss"), [rowData["text"] for rowData in signIn(portNumber, "ivy")[1]["arguments"]["inbox"] if rowData.get("state") == "failed"]), ("the address is taken", [], ["the address is taken"]))
    check("a refusal of the first ask leaves no request", (errorOf(ivyClient.ask("person-save", {"id": "", "name": "broken-one", "position": "boss=yes"}))[2], len(requestsFor("ivy"))), ("the address is taken", 2))

    print("-- 12. a feature that is asked for --")
    gusData = {"account": "gus", "name": "Gus", "email": "gus@example.org", "tier": "tier-moot", "keywords": []}
    writeJson("person-gus.json", gusData)
    def writeParts(**featureStates):
        writeJson("parts.json", {"command": "parts", "arguments": {"parts": [{"id": "notes"}, {"id": "lamp", "features": [{"id": featureName, "state": stateWord, "title": featureName.title(), "purpose": ""} for featureName, stateWord in featureStates.items()]}]}})

    def askedOf(socketClient):
        return {featureData["id"]: featureData.get("asked") for featureData in socketClient.ask("parts-read")["arguments"]["parts"][1]["features"]}

    def featuresFor(accountName):
        return [rowData for rowData in signIn(portNumber, accountName)[1]["arguments"]["inbox"] if rowData.get("kind") == "feature-request"]

    writeParts(dim="shown", log="shown", see="open")
    gusClient = signIn(portNumber, "gus")[0]
    check("only what is shown can be asked for, with a note that is a text", [errorOf(gusClient.ask("feature-request", requestArguments))[2] for requestArguments in ({"feature": "see"}, {"feature": "none"}, {"feature": ["dim"]}, {"feature": "dim", "note": 7}, {"feature": "dim", "note": "x" * 501})], ["no such feature to ask for"] * 3 + ["a note is a text of at most 500 characters"] * 2)
    check("it is taken, and stands beside the feature", (gusClient.ask("feature-request", {"feature": "dim", "note": " For the hall "})["arguments"], askedOf(gusClient)), ({"command": "feature-request"}, {"dim": "waiting", "log": None, "see": None}))
    gusClient.ask("feature-request", {"feature": "dim", "note": "again"})

    def toldOf(commandName):
        return [json.loads(toolCall.partition(" ")[2])["arguments"] for toolCall in toolCalls() if toolCall.startswith(commandName + " ")]

    check("the log is told of the first ask alone", [toldArguments["feature"] for toldArguments in toldOf("feature-request")], ["dim"])
    serviceProcess.kill()
    serviceProcess.wait()
    serviceProcess, portNumber = startService()
    check("the admins and the owners get it once, nobody else, and it outlives the service", [[[rowData[fieldName] for fieldName in ("name", "note", "text", "person", "keyword")] for rowData in featuresFor(accountName)] for accountName in ("ivy", "boss", "gus")], [[["Gus", "Dim", "For the hall", "gus", "feature:dim"]]] * 2 + [[]])
    gusClient, ivyClient, bossClient = [signIn(portNumber, personWord)[0] for personWord in ("gus", "ivy", "boss")]
    requestName = (featuresFor("ivy") or [{"id": ""}])[0]["id"]
    check("to dismiss one takes tier-admin, and one that is there", [errorOf(socketClient.ask("feature-request-drop", {"request": wrongName}))[2] for socketClient, wrongName in ((gusClient, requestName), (ivyClient, "feature-request:0"), (ivyClient, ["x"]))], ["this needs tier-admin"] + ["no such request"] * 2)
    check("a dismissed one leaves the inbox, and the person sees it and cannot ask again", (ivyClient.ask("feature-request-drop", {"request": requestName})["command"], featuresFor("boss"), askedOf(gusClient).get("dim"), errorOf(gusClient.ask("feature-request", {"feature": "dim"}))[2]), ("command-done", [], "dismissed", "your request for it was dismissed"))
    check("and of the dismissal, with whom and what it was about", toldOf("feature-request-drop"), [{"id": "gus", "keyword": "feature:dim"}])
    gusClient.ask("feature-request", {"feature": "log"})
    check("another one is taken", [rowData["keyword"] for rowData in featuresFor("ivy")], ["feature:log"])
    writeJson("person-gus.json", dict(gusData, keywords=["feature:log"]))
    gusClient.readNotices(1)
    check("one that is given leaves the inbox", (ivyClient.ask("person-keyword", {"id": "gus", "keyword": "feature:log", "act": "give"})["command"], featuresFor("boss")), ("command-done", []))
    check("and the window of the person is told at once", [noticeData["command"] for noticeData in gusClient.readNotices(8) if noticeData["command"] == "notify-user"], ["notify-user"])
    miaClient = signIn(portNumber, "mia", "role-day:*")[0]
    with open(scratchPath("person-mia.json"), encoding="utf-8") as miaStream:
        miaData = json.load(miaStream)
    writeJson("person-mia.json", dict(miaData, hidden={"role:day": ["hub-groups"]}))
    miaClient.readNotices(1)
    check("a setting of a role is told at once to who has the role", (ivyClient.ask("person-keyword", {"id": "role:day", "keyword": "hide:feature:hub-groups", "act": "give"})["command"], [noticeData["arguments"].get("groups", "groups" in noticeData["arguments"].get("user", {}).get("lists", [])) for noticeData in miaClient.readNotices(8) if noticeData["command"] in ("notify-groups", "notify-user")]), ("command-done", [[], False]))
    writeJson("person-mia.json", miaData)
    writeParts(dim="shown", oil="shown")
    gusClient.ask("feature-request", {"feature": "oil"})
    writeParts(dim="shown", oil="open")
    check("one that opened another way leaves it with the next look of the person", (len(featuresFor("ivy")), askedOf(gusClient), len(featuresFor("ivy"))), (1, {"dim": "dismissed", "oil": None}, 0))
    writeParts(dim="shown", oil="shown")
    gusClient.ask("feature-request", {"feature": "oil"})
    check("and so do those of a person who is removed", (len(featuresFor("ivy")), bossClient.ask("person-drop", {"id": "gus"})["command"], featuresFor("ivy")), (1, "command-done", []))
    gusClient.readNotices(1)
    os.unlink(scratchPath("person-gus.json"))
    check("a person who is suspended is signed out at once", (ivyClient.ask("person-suspend", {"id": "gus", "act": "suspend"})["command"], [noticeData["command"] for noticeData in gusClient.readNotices(8) if noticeData["command"] == "account-expected"]), ("command-done", ["account-expected"]))

    print("-- 12b. what a person asked for, in one list --")
    fayData = {"account": "fay", "name": "Fay", "email": "fay@example.org", "tier": "tier-contact", "keywords": []}
    writeJson("person-fay.json", fayData)
    writeParts(dim="shown", oil="shown")

    def ownRequests(socketClient, **askArguments):
        return [[rowData[fieldName] for fieldName in ("kind", "title", "state", "outcome")] for rowData in socketClient.ask("asks-read", askArguments)["arguments"].get("requests", [])]

    def asksTold(socketClient, waitSeconds):
        return [noticeData["command"] for noticeData in socketClient.readNotices(waitSeconds) if noticeData["command"] == "notify-asks"]

    fayClient, otherClient = signIn(portNumber, "fay")[0], signIn(portNumber, "fay")[0]
    danClient = signIn(portNumber, "dan")[0]
    check("one who asked for nothing has none", ownRequests(fayClient), [])
    fayClient.ask("feature-request", {"feature": "dim", "note": "For the hall"})
    fayClient.ask("feature-request", {"feature": "oil"})
    check("a feature that waits stands with the asks of the person", sorted(ownRequests(fayClient)), [["feature", "Dim", "open", "waiting"], ["feature", "Oil", "open", "waiting"]])
    dimRow = next((rowData for rowData in fayClient.ask("asks-read")["arguments"].get("requests", []) if rowData["title"] == "Dim"), {})
    check("with the fields of an ask, and what the person wrote", ([dimRow.get(fieldName) for fieldName in ("text", "answer", "answered", "by", "isSeen")], sorted(dimRow)), (["For the hall", "", "", "", True], ["answer", "answered", "asked", "by", "id", "isSeen", "kind", "outcome", "state", "text", "title"]))
    check("with no other person, and not again on a later page", (ownRequests(danClient), ownRequests(fayClient, after="inquiry-1")), ([], []))
    check("the other window of the person is told", set(asksTold(otherClient, 8)), {"notify-asks"})
    ivyClient.ask("feature-request-drop", {"request": next((rowData["id"] for rowData in featuresFor("ivy") if rowData["keyword"] == "feature:dim"), "")})
    check("a dismissal is told, and stands as the answer", (asksTold(otherClient, 8), sorted(ownRequests(fayClient))), (["notify-asks"], [["feature", "Dim", "answered", "dismissed"], ["feature", "Oil", "open", "waiting"]]))
    danClient.readNotices(1)
    ivyClient.ask("person-keyword", {"id": "fay", "keyword": "feature:oil", "act": "give"})
    check("so is a feature that was given, and nobody else is told", (asksTold(otherClient, 8), sorted(ownRequests(fayClient)), asksTold(danClient, 4)), (["notify-asks"], [["feature", "Dim", "answered", "dismissed"], ["feature", "Oil", "answered", "given"]], []))
    writeParts(dim="open", oil="shown")
    fayClient.ask("parts-read")
    check("one that opened another way is given, and one that was taken away can be asked for again", (ownRequests(fayClient), fayClient.ask("feature-request", {"feature": "oil"})["command"], sorted(ownRequests(fayClient))), ([["feature", "Dim", "answered", "given"]], "command-done", [["feature", "Dim", "answered", "given"], ["feature", "Oil", "open", "waiting"]]))
    kayClient = signIn(portNumber, "kay")[0]
    kayClient.ask("person-drop", {"id": "p7"})
    check("an act on a person that waits stands there too, with the act", [[rowData[fieldName] for fieldName in ("kind", "title", "state", "outcome", "action")] for rowData in kayClient.ask("asks-read")["arguments"].get("requests", []) if rowData["title"] == "p7"], [["person", "p7", "open", "open", "person-drop"]])
    kayClient.ask("act-as", {"role": "tier-admin:product-p1"})
    check("and not in a role that has no such act", [rowData for rowData in kayClient.ask("asks-read")["arguments"].get("requests", []) if rowData["kind"] == "person"], [])
    signIn(portNumber, "kay")[0].ask("person-request-drop", {"request": requestId("kay")})

    consoleRun = subprocess.run([sys.executable, os.path.join(codeFolder, "AgentsRigPortalConsole.py"), scratchPath("state"), "fay", "asked"], capture_output=True, text=True, timeout=60)
    check("a console of the person gives them too", [[rowLine.split("\t")[fieldIndex] for fieldIndex in (0, 2, 3, 6, 10, 11)] for rowLine in sorted(consoleRun.stdout.splitlines(), key=lambda rowLine: rowLine.split("\t")[3])], [["row", "feature", "Dim", "answered", "yes", "given"], ["row", "feature", "Oil", "open", "yes", "waiting"]])

    print("-- 13. the Hub looked at as another --")
    modelData["members"].append({"account": "ada", "group": "g1", "role": "admin"})
    writeJson("model.json", modelData)
    serviceProcess.kill()
    serviceProcess.wait()
    serviceProcess, portNumber = startService(MDAT_RIG_PORTAL_CHECK_SECONDS="1")
    def shownBy(noticeList):
        ## whom the last notification of a person shows, and who looks
        return [(noticeData["arguments"]["user"]["account"], noticeData["arguments"]["user"].get("looker")) for noticeData in noticeList if noticeData["command"] == "notify-user"][-1:]

    ivyClient, ivyData = signIn(portNumber, "ivy")
    otherWindow, danClient = SocketClient(portNumber), signIn(portNumber, "dan")[0]
    otherWindow.ask("restore-session", {"session": ivyData["arguments"]["session"]})
    check("to look takes tier-admin", errorOf(danClient.ask("look-at", {"person": "ada"}))[2], "this needs tier-admin")
    lookAnswer = ivyClient.ask("look-at", {"person": "ada"})
    lookNotices = ivyClient.readNotices(1)
    check("the window becomes that of the person, and says who looks", (lookAnswer["command"], shownBy(lookNotices)), ("command-done", [("ada", {"account": "ivy", "name": "Ivy"})]))
    check("with the groups and the inbox of the person", [[rowData["id"] for rowData in noticeData["arguments"][listName]] for listName in ("groups", "inbox") for noticeData in lookNotices if noticeData["command"] == "notify-" + listName], [["g1"], ["q1"]])
    check("the changed lists stand before the person is named", lookNotices[-1]["command"], "notify-user")
    check("the other window of the same person stays as it is", shownBy(otherWindow.readNotices(1)), [])
    with open(os.path.join(codeFolder, "rig-portal-commands.list"), encoding="utf-8") as listStream:
        ownCommands = [listLine.split("\t")[0] for listLine in listStream if listLine.rstrip("\n").split("\t")[4:5] == ["own"] and listLine.split("\t")[1] != "later"]
    callCount = len(toolCalls())
    refusedWords = {errorOf(ivyClient.ask(commandWord.partition(":")[0], {"action" if commandWord.startswith("execute-action:") else "tier": commandWord.partition(":")[2]} if ":" in commandWord else {}))[2] for commandWord in ownCommands}
    check("whatever writes is refused before the rig hears of it", (refusedWords, {"person-keyword", "question-answer", "execute-action:message", "look-at"} <= set(ownCommands), [toolCall.split(" ", 1)[0] for toolCall in toolCalls()[callCount:] if not toolCall.startswith("look-check ")]), ({"you only look here"}, True, []))
    check("and it is not offered there", [set(noticeData["arguments"]["user"]["offers"]) & set(ownCommands) for noticeData in lookNotices if noticeData["command"] == "notify-user"], [set()])
    ivyClient.ask("parts-read")
    partsInput = [json.loads(toolCall.split(" ", 1)[1])["person"] for toolCall in toolCalls() if toolCall.startswith("parts-read ")][-1]
    check("a read is made as the person, and the tool is told who looks, with which tier", (partsInput["account"], partsInput["looker"]), ("ada", {"account": "ivy", "name": "Ivy", "tier": "tier-admin"}))
    ivyClient.ask("look-end")
    endNotices = ivyClient.readNotices(1)
    check("the look ends, and the window is the own again", (shownBy(endNotices), [len(noticeData["arguments"]["groups"]) for noticeData in endNotices if noticeData["command"] == "notify-groups"]), ([("ivy", None)], [4]))
    ivyClient.ask("look-at", {"person": "ada"})
    ivyClient.readNotices(1)
    writeJson("person-ada.json", {"account": "ada", "name": "Ada Later", "email": "ada@example.org", "tier": "tier-client"})
    check("what changes about the person shows there", [noticeData["arguments"]["user"]["name"] for noticeData in ivyClient.readNotices(6) if noticeData["command"] == "notify-user"], ["Ada Later"])
    writeJson("look.refused", {})
    check("a look that may be no longer ends by itself", shownBy(ivyClient.readNotices(6)), [("ivy", None)])
    os.remove(scratchPath("look.refused"))
    ivyClient.ask("look-at", {"person": "ada"})
    check("a session that is opened again is the own", ivyClient.ask("restore-session", {"session": ivyData["arguments"]["session"]})["arguments"]["user"]["account"], "ivy")
    kayClient = signIn(portNumber, "kay")[0]
    kayClient.ask("look-at", {"person": "cal"})
    kayClient.ask("look-end")
    check("a look begins in the first role of the person, and its end gives the own one back", [noticeData["arguments"]["user"]["role"] for noticeData in kayClient.readNotices(1) if noticeData["command"] == "notify-user"], ["tier-admin:product-p1", "tier-admin:*"])
    writeJson("look.refused", {})
    check("one that nobody may look at is refused with the reason", errorOf(ivyClient.ask("look-at", {"person": "boss"}))[2], "no such person")

    print("-- 14. the waiting requests at a console of this host --")
    def askConsole(accountName, *consoleWords):
        consoleRun = subprocess.run([sys.executable, os.path.join(codeFolder, "AgentsRigPortalConsole.py"), scratchPath("state"), accountName, *consoleWords], capture_output=True, text=True, timeout=60)
        return consoleRun.returncode, consoleRun.stdout, consoleRun.stderr.strip()

    def consoleRows(accountName, kindName):
        rowList = [[json.loads('"%s"' % rowField) for rowField in rowLine.split("\t")[1:]] for rowLine in askConsole(accountName, "list")[1].splitlines()]
        return [dict(zip(("id", "kind", "name", "note", "text", "since", "action", "state", "answer", "mine", "arguments"), rowFields)) for rowFields in rowList if rowFields[1] == kindName]

    writeParts(dim="shown", oil="shown")
    writeJson("person-gus.json", gusData)
    serviceProcess.kill()
    serviceProcess.wait()
    with open(scratchPath("state/access-requests.json"), encoding="utf-8") as requestStream:
        accessRows = json.load(requestStream)
    accessRows["g0@example.org"]["note"] = "I mend\nthe \"lamps\"\tand \x1b’more"
    writeJson("state/access-requests.json", accessRows)
    writeJson("state/feature-requests.json", {})
    serviceProcess, portNumber = startService()
    signIn(portNumber, "gus")[0].ask("feature-request", {"feature": "oil", "note": "For the hall"})
    ivyClient, bossClient = [signIn(portNumber, personWord)[0] for personWord in ("ivy", "boss")]
    ivyClient.ask("person-drop", {"id": "p7"})
    check("an admin gets the three kinds, each as the Hub shows it", ([rowData for rowData in consoleRows("kay", "access") if rowData["name"] == "g0@example.org"][0]["text"], [[rowData[fieldName] for fieldName in ("name", "note", "text")] for rowData in consoleRows("kay", "feature-request")],
          [[rowData[fieldName] for fieldName in ("name", "note", "action", "state", "answer", "mine", "arguments")] for rowData in consoleRows("kay", "person-request") if rowData["name"] == "p7"]),
          ("I mend\nthe \"lamps\"\tand ’more", [["Gus", "Oil", "For the hall"]], [["p7", "ivy", "person-drop", "open", "", "", '{"id": "p7"}']]))
    check("one for a feature names the person and the keyword that gives it", json.loads(consoleRows("kay", "feature-request")[0]["arguments"]), {"id": "gus", "keyword": "feature:oil"})
    check("who asked sees that it is the own one, and the own answer", [[rowData["mine"], rowData["answer"]] for rowData in consoleRows("ivy", "person-request") if rowData["name"] == "p7"], [["yes", "yes"]])
    check("below tier-admin nothing is told, nor to an account that names nobody", [askConsole(accountName, "list")[:2] + (askConsole(accountName, "list")[2] != "",) for accountName in ("dan", "nobody")], [(1, "", True)] * 2)
    check("the reason is said", askConsole("dan", "list")[2], "this needs tier-admin")

    def consoleRole(accountName, *roleWords):
        ## what a console is told of the roles of its person, a row a line, and of the role asked for
        roleRows = [rowLine.split("\t") for rowLine in askConsole(accountName, "role", *roleWords)[1].splitlines()]
        return {rowKind: [rowFields[1:] for rowFields in roleRows if rowFields[0] == rowKind] for rowKind in ("role", "list", "offer", "shown")}

    kayUser = signIn(portNumber, "kay")[1]["arguments"]["user"]
    calFrame = signIn(portNumber, "cal", "tier-client:product-p2")[1]
    check("a console is told the roles of its person, below tier-admin too, and with none asked for it is told no more", (consoleRole("cal"), consoleRole("kay")["role"]),
          ({"role": [["tier-admin:product-p1", "tier-admin", "tier-admin", "Lamps", "part"], ["tier-client:product-p2", "tier-client", "tier-client", "Doors", "part"], ["role-support:*", "role:support", "tier-moot", "Support line", "part"]], "list": [], "offer": [], "shown": []},
           [[roleData["id"], roleData["keyword"], roleData["tier"], roleData["title"], "whole" if roleData["id"] == "tier-admin:*" else "part"] for roleData in kayUser["roles"]]))
    calRole = consoleRole("cal", "tier-client:product-p2")
    check("the role asked for gives what a window in it has", ([[rowFields[0] for rowFields in calRole[rowKind]] for rowKind in ("list", "offer")], sorted(calRole["shown"])),
          ([calFrame["arguments"]["user"][listName] for listName in ("lists", "offers")], sorted([[shownKind, shownId] for shownKind, shownIds in zip(("group", "person", "session", "ask"), (shownIn(calFrame)[fieldIndex] for fieldIndex in (2, 3, 4, 6))) for shownId in shownIds])))
    check("one that is not held is refused, and nothing is told", askConsole("cal", "role", "tier-owner:*"), (1, "", "the role is not held now"))
    adaData, callCount = signIn(portNumber, "ada")[1]["arguments"], len(toolCalls())
    ## the part on looks leaves it there
    os.remove(scratchPath("look.refused"))
    lookRun = askConsole("kay", "look", "ada")
    lookRows = [rowLine.split("\t") for rowLine in lookRun[1].splitlines()]
    check("an admin is told what another person sees, as the own window of that person has it", (lookRun[::2], [rowFields[1:3] for rowFields in lookRows if rowFields[0] == "person"], [rowFields[1] for rowFields in lookRows if rowFields[0] == "list"], *(sorted(rowFields[1:3] for rowFields in lookRows if rowFields[0] == rowKind) for rowKind in ("group", "member", "session"))),
          ((0, ""), [["ada", adaData["user"]["name"]]], adaData["user"]["lists"], *([list(rowPair) for rowPair in sorted({(rowData[fieldName], rowData.get("name", "")) for rowData in adaData[listName]})] for listName, fieldName in (("groups", "id"), ("members", "account"), ("links", "device")))))
    check("the look names each role the person holds, and the one a window opens in", [rowFields[1:] for rowFields in lookRows if rowFields[0] == "role"],
          [["shown" if roleData["id"] == adaData["user"]["role"] else "held", roleData["keyword"], roleData["title"]] for roleData in adaData["user"]["roles"]])
    check("some of each kind stands there, and the look is one call for the log under the name of who looks", ([any(rowFields[0] == rowKind for rowFields in lookRows) for rowKind in ("group", "member", "session")], [toolCall.split(" ", 1)[0] for toolCall in toolCalls()[callCount:]], lastInput()["person"]["account"], lastInput()["arguments"]), ([True] * 3, ["look-at"], "kay", {"person": "ada"}))
    writeJson("look.refused", {})
    check("below tier-admin nobody is looked at, and a refusal comes with its reason", [askConsole(accountName, "look", "ada") for accountName in ("dan", "kay")], [(1, "", "this needs tier-admin"), (1, "", "no such person")])
    os.remove(scratchPath("look.refused"))
    requestName = [rowData["id"] for rowData in consoleRows("kay", "person-request") if rowData["name"] == "p7"][0]
    check("an answer that is none, a request that is not there and one of another kind are refused", [askConsole("kay", "answer", *answerWords)[::2] for answerWords in ((requestName, "maybe"), ("person-request:0", "yes"), (consoleRows("kay", "feature-request")[0]["id"], "yes"))],
          [(1, "the answer is yes or no"), (1, "no such request"), (1, "it is dismissed, or done where the people are")])
    ivyClient.readNotices(1)
    check("an answer given here counts as that person’s", (askConsole("kay", "answer", requestName, "no")[0], lastInput()["answers"], lastInput()["actor"]), (0, "ivy=yes kay=no", {"account": "kay", "role": "team"}))
    check("one that still waits for others is said to wait", askConsole("kay", "answer", requestName, "no")[1], "waits\topen\n")
    check("nobody but the asker takes it back", askConsole("kay", "drop", requestName)[::2], (1, "no such request"))
    openMoment, callCount, answerFrames = time.time(), len(toolCalls()), []
    answerThreads = [threading.Thread(target=answerWay) for answerWay in (lambda: answerFrames.append(bossClient.ask("person-request-answer", {"request": requestName, "answer": "yes"})["command"] == "command-done"), lambda: answerFrames.append(askConsole("boss", "answer", requestName, "yes")[0] == 0))]
    for answerThread in answerThreads:
        answerThread.start()
    for answerThread in answerThreads:
        answerThread.join()
    check("a window and a console that answer at the same moment do it once", (sorted(answerFrames), len(toolCalls()) - callCount), ([False, True], 1))
    check("the open window of the asker is told", [rowData["state"] for noticeData in ivyClient.readNotices(4) if noticeData["command"] == "notify-inbox" for rowData in noticeData["arguments"]["inbox"] if rowData.get("name") == "p7"][-1:], ["agreed"])
    check("and the asker forgets it here", (askConsole("ivy", "drop", requestName)[:2], [rowData for rowData in consoleRows("ivy", "person-request") if rowData["name"] == "p7"]), ((0, "done\n"), []))
    accessName = [rowData["id"] for rowData in consoleRows("kay", "access") if rowData["name"] == "g0@example.org"][0]
    check("a request for access is dismissed by its row, under the name of who did it", (askConsole("kay", "drop", accessName)[:2], lastInput()["person"]["account"], lastInput()["arguments"], accessName in [rowData["id"] for rowData in consoleRows("kay", "access")]),
          ((0, "done\n"), "kay", {"address": "g0@example.org"}, False))
    check("and so is one for a feature", (askConsole("ivy", "drop", consoleRows("ivy", "feature-request")[0]["id"])[:2], toldOf("feature-request-drop")[-1], consoleRows("ivy", "feature-request")), ((0, "done\n"), {"id": "gus", "keyword": "feature:oil"}, []))

    def sendLine(lineText):
        startFolder = os.getcwd()
        os.chdir(scratchPath("state"))
        with socket.socket(socket.AF_UNIX) as consoleSocket:
            consoleSocket.settimeout(20)
            consoleSocket.connect("console.sock")
            os.chdir(startFolder)
            consoleSocket.sendall(lineText.encode("utf-8") + b"\n")
            return json.loads(consoleSocket.makefile().readline())

    callCount = len(toolCalls())
    check("nothing else is served there, and what is no frame is refused", [sendLine(lineText)["arguments"].get("detail") for lineText in ('{"account":"boss","sequence":1,"command":"person-keyword","arguments":{"id":"p5","keyword":"feature:oil","act":"give"}}', "[]", "no frame")] + [len(toolCalls()) - callCount],
          ["the command is not served"] + ["a frame of a console names its account and a command"] * 2 + [0])
    def personAsk(accountName, commandName, **personValues):
        personRun = subprocess.run([sys.executable, os.path.join(codeFolder, "AgentsRigPortalConsole.py"), scratchPath("state"), accountName, "person", commandName], input="".join("%s=%s\n" % personValue for personValue in personValues.items()), capture_output=True, text=True, timeout=60)
        return personRun.returncode, personRun.stdout, personRun.stderr.strip()

    check("an act on a person is done with the rights and under the name of who asks", (personAsk("kay", "person-suspend", id="p5", act="suspend")[:2], toolCalls()[-1].split(" ", 1)[0], lastInput()["person"]["account"], lastInput()["arguments"]), ((0, "done\n"), "person-suspend", "kay", {"id": "p5", "act": "suspend"}))
    check("one on an admin waits for the others, and stands with them", (personAsk("kay", "person-drop", id="p9")[:2], [rowData["mine"] for rowData in consoleRows("kay", "person-request") if rowData["name"] == "p9"], [rowData["mine"] for rowData in consoleRows("ivy", "person-request") if rowData["name"] == "p9"]), ((0, "waits\topen\n"), ["yes"], [""]))
    check("what cannot be done is refused with the reason", personAsk("kay", "person-save", id="", name="broken-one", position="boss=yes"), (1, "", "the address is taken"))
    check("what is read comes as the service gives it", (personAsk("kay", "person-read", id="p5")[0], toolCalls()[-1].split(" ", 1)[0]), (0, "person-read"))
    check("below tier-admin nobody is read or changed, and nothing else is served", [personAsk(accountName, commandName, id="p5")[::2] for accountName, commandName in (("dan", "person-read"), ("dan", "person-drop"), ("kay", "drop-account"))], [(1, "this needs tier-admin")] * 2 + [(1, "the command is not served")])
    check("only the account of the service opens the socket", oct(os.stat(scratchPath("state/console.sock")).st_mode & 0o777), "0o600")
    ivyClient.readNotices(1)
    writeJson("model.json", dict(modelData, addresses=[{"address": "g1@example.org"}]))
    ivyClient.readNotices(8)
    check("an address that a contact holds now stands there no more", "g1@example.org" in [rowData["name"] for rowData in consoleRows("kay", "access")], False)
    secondRun = subprocess.run([sys.executable, os.path.join(codeFolder, "AgentsRigPortalService.py"), "--listen", "127.0.0.1:%d" % portNumber, "--path", "/api", "--commands", os.path.join(codeFolder, "rig-portal-commands.list"), "--state-root", scratchPath("state"),
                                "--model-program", scratchPath("model.sh"), "--tool-program", scratchPath("tool.sh"), "--console-program", scratchPath("sign-in.sh")], capture_output=True, text=True, timeout=60)
    check("a second start on the same port ends, and takes nothing from the one that runs", (secondRun.returncode != 0, askConsole("kay", "list")[0]), (True, 0))
    serviceProcess.kill()
    serviceProcess.wait()
    writeJson("model.json", dict(modelData, addresses=[{"address": "g1@example.org"}, {"address": "g2@example.org"}]))
    check("with no service it says so", askConsole("kay", "list"), (1, "", "the service of the Hub does not run on this host, or it is an older one: start it again"))
    serviceProcess, portNumber = startService()
    check("and the next start takes the place over, with no window open too: what a contact holds stands there no more", [rowName in [rowData["name"] for rowData in consoleRows("kay", "access")] for rowName in ("g1@example.org", "g2@example.org", "g3@example.org")], [False, False, True])
finally:
    serviceProcess.kill()

with open(scratchPath("service.err"), encoding="utf-8") as errorStream:
    check("no error was left unhandled", "Traceback" in errorStream.read(), False)
print("%d PASS, %d FAIL" % (caseCounts["PASS"], caseCounts["FAIL"]))
sys.exit(1 if caseCounts["FAIL"] else 0)
