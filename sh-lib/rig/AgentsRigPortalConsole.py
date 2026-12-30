#!/usr/bin/env python3
## AgentsRigPortalConsole.py <state folder> <login account> list | answer <request> yes|no | drop <request> -- the waiting requests of the Hub for a console of this host. It asks the running service (AgentsRigPortalService.py),
## which knows the person by the login account and decides what that person may see and do. It writes nothing itself.
##   list     a line for each request: `row`, then the fields of ROW_FIELDS, `mine` (yes for one the person asked for) and `arguments`, the values of the act as JSON, for a feature the ones that give it. Each field is the inside of a JSON string
##            what a terminal would obey is left out of every text: a stranger wrote some of them
##   answer   agrees with a request about a person or refuses it: `done` where the act was done, `waits<TAB><state>` where others have to answer too, or where it was refused
##   drop     dismisses a request for access or for a feature, and takes an own one about a person back: `done`
## Exit 1 with the reason. Standard library only.

import json
import os
import pwd
import socket
import sys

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
