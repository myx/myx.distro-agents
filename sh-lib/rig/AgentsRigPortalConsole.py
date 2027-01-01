#!/usr/bin/env python3
## AgentsRigPortalConsole.py <state folder> <login account> list | asked | answer <request> yes|no | drop <request> | person <command> | role [<role>] | look <person> -- the waiting requests of the Hub, the acts on a person, and what a role or another person is shown, for a console of this host. It asks the running service (AgentsRigPortalService.py),
## which knows the person by the login account and decides what that person may see and do. It writes nothing itself.
##   list     a line for each request: `row`, then the fields of ROW_FIELDS, `mine` (yes for one the person asked for) and `arguments`, the values of the act as JSON, for a feature the ones that give it. Each field is the inside of a JSON string
##            what a terminal would obey is left out of every text: a stranger wrote some of them
##   asked    what the person asked for that admins decide, a line for each as AgentsRigPortalAsksRows.awk gives an ask, then its outcome, the act on a person and the word of that act
##   answer   agrees with a request about a person or refuses it: `done` where the act was done, `waits<TAB><state>` where others have to answer too, or where it was refused
##   drop     dismisses a request for access or for a feature, and takes an own one about a person back: `done`
##   person   a command of the Hub on a person, its arguments on stdin, a line `<name>=<value>` each; of a contact that is saved, what is not given stays. It gives `done`, `waits<TAB><state>` where the admins decide together, or what a read answers:
##            a line for each value, `<name><TAB><value>`, for a list one for each entry with the values of that entry, and after an entry a line `way<TAB><its first value><TAB><values>` for each way it came
##   role     a line for each role of the person: `role<TAB><role><TAB><keyword><TAB><tier><TAB><title><TAB>` and `whole` for the tier in the whole team, else `part`. With a role, also what a window in it has: `list<TAB><name>`, `offer<TAB><command>` and
##            `shown<TAB><kind><TAB><id>`, whose kind is group, person, session or ask
##   look     what a contact, or a role as `role:<id>`, has in a window of their own: `person<TAB><account><TAB><name><TAB><tier>`, `role<TAB><shown, for the one a window opens in, or held><TAB><keyword><TAB><title>` for each role, `list` and `offer` as of a role, and a line for each `group`, `member` and `session`: its kind of row, ID and name
## Exit 1 with the reason. Standard library only.

import json
import os
import pwd
import socket
import sys
import time
from calendar import timegm

ROW_FIELDS = ("id", "kind", "name", "note", "text", "since", "action", "state", "answer")
WAIT_SECONDS = 150


def refuse(reasonText):
    sys.stderr.write(reasonText + "\n")
    sys.exit(1)


def askService(commandName, argumentData):
    with socket.socket(socket.AF_UNIX, socket.SOCK_STREAM) as consoleSocket:
        consoleSocket.settimeout(WAIT_SECONDS)
        try:
            consoleSocket.connect("console.sock")
            consoleSocket.sendall(json.dumps({"account": accountName, "sequence": 1, "command": commandName, "arguments": argumentData}).encode("utf-8") + b"\n")
            with consoleSocket.makefile("r", encoding="utf-8") as lineStream:
                answerLine = lineStream.readline()
        except (FileNotFoundError, ConnectionRefusedError):
            refuse("the service of the Hub does not run on this host, or it is an older one: start it again")
        except socket.timeout:
            refuse("no answer in %d seconds. What was asked may still be done: read the list again" % WAIT_SECONDS)
        except OSError as socketError:
            refuse("the service of the Hub cannot be asked: %s" % socketError)
    if not answerLine:
        refuse("the service of the Hub ended before it answered. Read the list again")
    answerData = json.loads(answerLine)
    if answerData["command"] == "notify-error":
        refuse(answerData["arguments"]["detail"])
    return answerData


def plainText(fieldValue):
    return "".join(oneChar for oneChar in fieldValue if oneChar.isprintable() or oneChar in "\n\t") if isinstance(fieldValue, str) else fieldValue


def printRow(*rowValues):
    print("\t".join(("yes" if rowValue else "no") if isinstance(rowValue, bool) else " ".join(plainText(" ".join(rowValue) if isinstance(rowValue, list) else rowValue).split()) for rowValue in rowValues))


stateFolder, accountName, consoleAct = sys.argv[1:4]
try:
    ## the socket is named inside its folder, as the service does
    os.chdir(stateFolder)
except FileNotFoundError:
    refuse("no Hub was started on this host")
except PermissionError:
    folderOwner = os.stat(stateFolder).st_uid
    try:
        folderOwner = pwd.getpwuid(folderOwner).pw_name
    except KeyError:
        pass
    refuse("the Hub of this host runs under the account %s, and its requests are answered from a console of that account" % folderOwner)
if consoleAct == "person":
    personValues = dict(inputLine.rstrip("\n").partition("=")[::2] for inputLine in sys.stdin if inputLine.strip())
    if sys.argv[4] == "person-save" and personValues.get("id"):
        knownValues = askService("person-read", {"id": personValues["id"]})["arguments"]
        personValues = {**{valueName: valueText for valueName, valueText in knownValues.items() if isinstance(valueText, str)}, **personValues}
    answerData = askService(sys.argv[4], personValues)
    if answerData["command"] in ("command-done", "person-request"):
        printRow(*(("done",) if answerData["command"] == "command-done" else ("waits", answerData["arguments"]["state"])))
        sys.exit(0)
    for valueName, valueHeld in answerData["arguments"].items():
        for entryHeld in valueHeld if isinstance(valueHeld, list) else [valueHeld]:
            entryValues = list(entryHeld.values()) if isinstance(entryHeld, dict) else [entryHeld]
            entryWays = entryHeld["ways"] if isinstance(entryHeld, dict) and "ways" in entryHeld else []
            printRow(valueName, *(entryValue for entryValue in entryValues if entryValue is not entryWays))
            for wayHeld in entryWays:
                printRow("way", entryValues[0], *wayHeld.values())
    sys.exit(0)
if consoleAct == "role":
    shownData = askService("role-read", {"role": "".join(sys.argv[4:5])})["arguments"]
    for roleData in shownData["user"]["roles"]:
        printRow("role", *(roleData[fieldName] for fieldName in ("id", "keyword", "tier", "title")), "part" if roleData["groups"] or roleData["keyword"].startswith("role:") else "whole")
    if sys.argv[4:]:
        for rowKind, listName in (("list", "lists"), ("offer", "offers")):
            for shownName in shownData["user"][listName]:
                printRow(rowKind, shownName)
        for shownKind, shownIds in shownData["shown"].items():
            for shownId in shownIds:
                printRow("shown", shownKind, shownId)
    sys.exit(0)
if consoleAct == "look":
    shownData = askService("look-read", {"person": sys.argv[4]})["arguments"]
    printRow("person", *(shownData["user"][fieldName] for fieldName in ("account", "name", "type")))
    for roleData in shownData["user"]["roles"]:
        printRow("role", "shown" if roleData["id"] == shownData["user"]["role"] else "held", roleData["keyword"], roleData["title"])
    for rowKind, listName in (("list", "lists"), ("offer", "offers")):
        for shownName in shownData["user"][listName]:
            printRow(rowKind, shownName)
    ## one that stands in several workspaces is told once
    for rowKind, listName, fieldName in (("group", "groups", "id"), ("member", "members", "account"), ("session", "links", "device")):
        for shownPair in dict.fromkeys((rowData[fieldName], rowData.get("name", "")) for rowData in shownData[listName]):
            printRow(rowKind, *shownPair)
    sys.exit(0)
if consoleAct == "asked":
    for rowData in askService("requests-own", {})["arguments"]["requests"]:
        ## the moments in the form of an inbox item, so that all asks stand in one order
        for fieldName in ("asked", "answered"):
            rowData[fieldName] = rowData[fieldName] and time.strftime("%Y-%m-%d %H:%M %z", time.localtime(timegm(time.strptime(rowData[fieldName], "%Y-%m-%dT%H:%M:%SZ"))))
        rowFields = [plainText(rowData.get(fieldName, "")) for fieldName in ("id", "kind", "title", "text", "asked", "state", "answer", "answered", "by")] + ["yes"] + [plainText(rowData.get(fieldName, "")) for fieldName in ("outcome", "action", "act")]
        print("\t".join(["row"] + [json.dumps(fieldText, ensure_ascii=False)[1:-1] for fieldText in rowFields]))
    sys.exit(0)
requestRows = askService("requests-read", {})["arguments"]["requests"]
if consoleAct == "list":
    for rowData in requestRows:
        actValues = {"id": rowData["person"], "keyword": rowData["keyword"]} if rowData["kind"] == "feature-request" else rowData.get("arguments", {})
        rowFields = [plainText(rowData.get(fieldName, "")) for fieldName in ROW_FIELDS]
        rowFields += ["yes" if rowData["kind"] == "person-request" and rowData["note"] == rowData["account"] else "", json.dumps({valueName: plainText(valueText) for valueName, valueText in actValues.items()}, ensure_ascii=False)]
        print("\t".join(["row"] + [json.dumps(fieldText, ensure_ascii=False)[1:-1] for fieldText in rowFields]))
    sys.exit(0)
rowData = next((rowData for rowData in requestRows if rowData["id"] == sys.argv[4]), None)
if rowData is None:
    refuse("no such request")
if consoleAct == "answer":
    if rowData["kind"] != "person-request":
        refuse("it is dismissed, or done where the people are")
    answerData = askService("person-request-answer", {"request": rowData["id"], "answer": sys.argv[5]})
elif rowData["kind"] == "access":
    answerData = askService("access-request-drop", {"address": rowData["name"]})
else:
    answerData = askService(rowData["kind"] + "-drop", {"request": rowData["id"]})
print("done" if answerData["command"] == "command-done" else "waits\t" + answerData["arguments"]["state"])
