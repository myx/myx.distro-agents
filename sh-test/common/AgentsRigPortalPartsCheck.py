#!/usr/bin/env python3
## AgentsRigPortalPartsCheck.py <package> -- the cases of AgentsRigPortalPartsCheck.test.sh, which makes the scratch workspace. One line a case, and exit 1 with any failed.

import glob
import json
import os
import shutil
import signal
import subprocess
import sys
import threading
import time
import types

rigFolder = os.path.join(sys.argv[1], "sh-lib/rig")
sourceFolder = os.path.join(os.environ["MMDAPP"], "source/farm")
sys.path.insert(0, rigFolder)
import AgentsRigPortalApi as portalApi

caseCounts = {"PASS": 0, "FAIL": 0}


def check(caseText, gotValue, wantValue):
    caseWord = "PASS" if gotValue == wantValue else "FAIL"
    caseCounts[caseWord] += 1
    print("  %s  %s" % (caseWord, caseText) + ("" if caseWord == "PASS" else "\n        got:  %r\n        want: %r" % (gotValue, wantValue)), flush=True)


def askTool(commandName, accountName, tierName, commandArguments, roleName=""):
    ## the arguments of the frame, or the exit status and the last line of the reason. A role by keyword goes apart from that of a group, as the service sends it
    isKeywordRole = roleName.startswith("role:")
    runResult = subprocess.run(["bash", os.path.join(rigFolder, "AgentsRigPortalTool.sh"), commandName],
                               input=json.dumps({"person": {"account": accountName, "name": accountName.title(), "tier": tierName}, "role": "" if isKeywordRole else roleName, "keywordRole": roleName if isKeywordRole else "", "arguments": commandArguments}), capture_output=True, text=True)
    if runResult.returncode != 0:
        return runResult.returncode, (runResult.stderr.strip().splitlines() or [""])[-1]
    return json.loads(runResult.stdout)["arguments"]


def partsOf(accountName, tierName, roleName=""):
    answerData = askTool("parts-read", accountName, tierName, {}, roleName)
    return {partData["id"]: partData["calls"] for partData in answerData["parts"]} if isinstance(answerData, dict) else answerData


def callPart(accountName, tierName, partName, callName, partValues={}, roleName=""):
    return askTool("part-call", accountName, tierName, {"part": partName, "call": callName, "values": partValues}, roleName)


def logRows(firstField=2):
    ## what the log says after its two moments, or from an earlier field
    rowList = []
    for logFile in sorted(glob.glob(os.path.join(os.environ["MMDAPP"], ".local/parts/writes.*.log"))):
        with open(logFile, encoding="utf-8") as logStream:
            rowList += [logLine.rstrip("\n").split("\t")[firstField:] for logLine in logStream]
    return rowList


TEAM_TIERS, OTHER_TIERS = [[namePrefix + nameEnd for nameEnd in nameEnds.split()] for namePrefix, nameEnds in (("tier-", "moot contact client admin owner"), ("level-", "a b c d e"))]


def rowsOfGauge(heldTier, tierWords):
    ## what the program says of the part `gauge` for somebody at that tier, with other names for the tiers in all it reads, and back in the names of the team
    def renamed(plainText, fromWords, toWords):
        for fromWord, toWord in zip(fromWords, toWords):
            plainText = plainText.replace(fromWord, toWord)
        return plainText
    namedSource = os.path.join(os.environ["MMDAPP"], ".local/temp/named-parts")
    namedList = os.path.join(namedSource, "web-one/data/portal/part.list")
    os.makedirs(os.path.dirname(namedList), exist_ok=True)
    with open(os.path.join(sourceFolder, "web-one/data/portal/part.list"), encoding="utf-8") as listStream:
        listText = listStream.read()
    with open(namedList, "w", encoding="utf-8") as listStream:
        listStream.write(renamed(listText, TEAM_TIERS, tierWords))
    runResult = subprocess.run(["awk", "-f", os.path.join(rigFolder, "AgentsRigSyntaxFields.awk"), "-f", os.path.join(rigFolder, "AgentsRigPortalParts.awk"), "-", namedList],
                               input="tiers\t%s\nheld\tweb-one\t%s\ndeclared\tweb-one\tgauge\tdata/portal\n" % (" ".join(tierWords), renamed(heldTier, TEAM_TIERS, tierWords)),
                               env={**os.environ, "PARTS_SOURCE": namedSource, "LC_ALL": "C"}, capture_output=True, text=True, check=True)
    return renamed(runResult.stdout, tierWords, TEAM_TIERS)


SET_CALL = {"call": "set", "mode": "write", "purpose": 'Sets the "gauge"', "fields": [
    {"name": "level", "kind": "choice", "label": "Level", "required": True, "options": ["low", "high"]},
    {"name": "note", "kind": "text", "label": "Note", "required": False}]}
SET_FORM = '<h2>How "far"</h2>\n<form-field name="level"></form-field>\n'
GAUGE, METER, NOTES, LAMP = {"gauge": ["home", "set"]}, {"meter": ["home", "waiting", "turn"]}, {"notes": ["home"]}, {"lamp": ["home"]}
check("the owner opens every part with every call, one that names a folder outside or none at all is passed over", partsOf("boss", "tier-owner"), {"gauge": ["home", "set", "reset"], "meter": [*METER["meter"], "totals"], **NOTES, **LAMP})
ownerParts = askTool("parts-read", "boss", "tier-owner", {})["parts"]
check("a part says its name, its icon and the call that opens it; of two with one id the first stays", [partData for partData in ownerParts if partData["id"] == "gauge"], [{"id": "gauge", "name": 'The "gauge"', "icon": "line", "start": "home", "calls": ["home", "set", "reset"], "described": [SET_CALL, {"call": "reset", "mode": "write", "purpose": "Starts again", "fields": []}], "forms": {"set": SET_FORM}}])
check("a part that describes no call says so", [partData["described"] for partData in ownerParts if partData["id"] == "notes"], [[]])
meterShows = [{rowName: partData.get(rowName) for rowName in ("inbox", "dashboard", "directory")} for partData in ownerParts + askTool("parts-read", "hal", "tier-client", {})["parts"] if partData["id"] == "meter"]
check("a part names the first reading call for the inbox, the dashboard and the directory, and only to those who may make it", meterShows, [{"inbox": "waiting", "dashboard": "totals", "directory": "home"}, {"inbox": "waiting", "dashboard": None, "directory": "home"}])
clientRun = subprocess.run(["bash", os.path.join(rigFolder, "AgentsRigPortalTool.sh"), "parts-read"], input=json.dumps({"person": {"account": "hal", "tier": "tier-client"}, "role": "", "arguments": {}}), capture_output=True, text=True)
check("a template goes only with a call the person may make, and one too long for a form does not go at all", [partData.get("forms") for partData in ownerParts + askTool("parts-read", "hal", "tier-client", {})["parts"] if partData["id"] == "meter"], [{"totals": SET_FORM}, None])
check("the log blames the row of a call that writes, and no row of a call the person may not make", [logLine.split(": meter: ")[1] for logLine in clientRun.stderr.splitlines() if ": meter: " in logLine], ["the call turn writes, so the inbox cannot use it: passed over", "the form of home is no file of at most 8192 bytes: passed over"])
check("the log names a template that is outside its project or not there", sorted(logLine.split(": gauge: ")[1] for logLine in clientRun.stderr.splitlines() if ": gauge: the form" in logLine), ["the form of home is no file of at most 8192 bytes: passed over"])
check("a part that brings nothing says nothing of it", [set(partData) & {"inbox", "dashboard", "directory"} for partData in ownerParts if partData["id"] != "meter"], [set()] * 3)
check("a call is described to those who may make it, without a field that is wrong", [partData["described"] for partData in askTool("parts-read", "hal", "tier-client", {})["parts"] if partData["id"] == "gauge"], [[SET_CALL]])
check("a client of the team opens the parts of every product, without the call of an admin", partsOf("hal", "tier-client"), {**GAUGE, **METER, **NOTES, **LAMP})
check("a lower tier for a product counts before the team tier", partsOf("gil", "tier-client"), {**METER, **NOTES, **LAMP})
plainRows = [rowsOfGauge(heldTier, TEAM_TIERS) for heldTier in ("tier-client", "tier-admin")]
check("the program knows the tiers by their row alone: others in all it reads give the same rows, with the call of an admin for an admin only", ([rowsOfGauge(heldTier, OTHER_TIERS) for heldTier in ("tier-client", "tier-admin")], ["call\tgauge\treset\twrite" in plainText for plainText in plainRows]), (plainRows, [False, True]))
check("so it does for an admin of the team, whatever tier the service names", [partsOf("kim", tierName)["gauge"] for tierName in ("tier-admin", "tier-owner")], [GAUGE["gauge"]] * 2)
check("an admin of one product has its part whole, and no part of another", partsOf("ada", "tier-contact"), {"gauge": ["home", "set", "reset"], **NOTES})
check("a role in one product shows the parts of that product alone", [partsOf("hal", "tier-client", "product:zeta"), partsOf("boss", "tier-owner", "product:rmm2")], [METER, {"gauge": ["home", "set", "reset"]}])
check("in the role of the team an admin of one product has nothing of that product, and in the role of two products the parts of both are there", [partsOf("ada", "tier-contact", "team"), partsOf("hal", "tier-client", "product:rmm2 product:zeta")], [NOTES, {**GAUGE, **METER}])
check("a contact with no product opens the part for contacts, and nobody asks for one the rig does not know", [partsOf("ben", "tier-contact"), partsOf("stranger", "tier-owner")[0]], [NOTES, 2])

LAMP_FEATURES = {"lamp-see": ("See the lamp", "Shows it"), "lamp-dim": ('Dim the "lamp"', "Makes it darker"), "lamp-log": ("Log", "Who dimmed it")}


def lampOf(accountName, roleName=""):
    ## the calls and the features of the lamp, its form for `dim`, and the call that opens it; nothing where the part is not offered
    lampParts = [partData for partData in askTool("parts-read", accountName, "tier-client", {}, roleName)["parts"] if partData["id"] == "lamp"]
    return [(partData["start"], partData["calls"], {featureData["id"]: featureData["state"] for featureData in partData["features"] if (featureData["title"], featureData["purpose"]) == LAMP_FEATURES[featureData["id"]]},
             [fieldData["name"] for callData in partData["described"] for fieldData in callData["fields"]]) for partData in lampParts]


check("a call opens by its feature, one with a feature nobody declares by none, and a hidden feature is not named", lampOf("hal"), [("home", ["home"], {"lamp-see": "open"}, [])])
check("a role by keyword opens what it gives, and a field that needs another feature is cut out", lampOf("ida", "role:bench"), [("home", ["home", "dim"], {"lamp-see": "open", "lamp-dim": "open"}, ["level"])])
check("what is open from a client up is not there in a role by keyword that does not give it", lampOf("lil", "role:lighting"), [("dim", ["dim"], {"lamp-dim": "open"}, ["level"])])
check("in another role it does not", lampOf("lil", "role:shopper"), [("", [], {"lamp-dim": "shown"}, [])])
check("with no role chosen the most open word of the roles counts, and one that hides counts before the default", lampOf("lil"), [("dim", ["dim"], {"lamp-dim": "open"}, ["level"])])
check("a part with nothing but a feature that is shown stands there, so the person can ask for it", lampOf("sam"), [("", [], {"lamp-dim": "shown"}, [])])
check("in the role of a product a part of no product is not there", lampOf("boss", "product:rmm2"), [])
check("a call of a feature that is shown or hidden is refused as one that is not there", [callPart("sam", "tier-client", "lamp", "dim"), callPart("hal", "tier-owner", "lamp", "dim"), callPart("lil", "tier-client", "lamp", "dim", {}, "role:shopper")], [(1, "the part has no such call")] * 3)
check("a value for a field that was cut out is refused", callPart("lil", "tier-client", "lamp", "dim", {"level": "3", "timer": "9"}), (1, "the call has no such field: timer"))
lampGiven = callPart("ida", "tier-client", "lamp", "home", {"line": "a \\ \"b\""}, "role:bench")["given"]
check("the program gets the person with keywords, features and what is said of them, the role and the values", lampGiven, {"person": {"account": "ida", "name": "Ida", "tier": "tier-client", "keywords": ["role:bench", "role:lighting", "feature:lamp-see", "feature:lamp-dim", "x:lamp:7"], "meta": ["Desk 4"], "features": {"lamp-see": "open", "lamp-dim": "open", "lamp-log": "hidden"}}, "role": "role:bench", "arguments": {"part": "lamp", "call": "home", "values": {"line": "a \\ \"b\""}}})
PRICE_TABLE = {"kind": "table", "columns": ["Lamp", "Unit price"], "rows": [["desk", 5], {"cells": ["hall", 7], "menu": []}]}
NAMED_TABLE = {"kind": "table", "columns": [{"name": "lamp"}, {"name": "price", "kind": "number"}], "rows": [{"cells": {"lamp": "desk", "price": 5}}, {"lamp": "hall", "price": 7}]}
LAMP_RECORD = {"kind": "message", "text": "Sold", "detail": {"kind": "record", "fields": [["Unit price", 5], ["Place", "hall"], {"name": "price"}, {"name": "parts", "kind": "rows", "fields": [{"name": "part"}, {"name": "price"}]}], "values": {"price": 5, "parts": [{"part": "bulb", "price": 1}, ["wire", 2]]}}}


def lampBlocks(accountName, roleName=""):
    return callPart(accountName, "tier-client", "lamp", "home", {"line": "please-give", "blocks": [PRICE_TABLE, NAMED_TABLE, LAMP_RECORD]}, roleName)["blocks"]


check("who has the feature gets every column of an answer", lampBlocks("ida", "role:bench"), [PRICE_TABLE, NAMED_TABLE, LAMP_RECORD])
check("anyone else gets a table without the columns that need it, whether its rows are lists or name them", lampBlocks("hal")[:2], [
    {"kind": "table", "columns": ["Lamp"], "rows": [["desk"], {"cells": ["hall"], "menu": []}]},
    {"kind": "table", "columns": [{"name": "lamp"}], "rows": [{"cells": {"lamp": "desk"}}, {"lamp": "hall"}]}])
check("and a record inside another block without such a field, in the rows it holds too", lampBlocks("hal")[2], {"kind": "message", "text": "Sold", "detail": {"kind": "record", "fields": [["Place", "hall"], {"name": "parts", "kind": "rows", "fields": [{"name": "part"}]}], "values": {"parts": [{"part": "bulb"}, ["wire"]]}}})

DIM_ITEM, HOME_ITEM = {"name": "Dim", "call": "dim"}, {"name": "Home", "call": "home"}
CALL_DATA = {"kind": "record", "fields": [{"name": "call"}], "values": {"call": "dim"}}
CALL_BLOCKS = [
    {"kind": "record", "fields": [], "values": {}, "commands": [DIM_ITEM, HOME_ITEM]},
    {"kind": "table", "columns": ["Lamp"], "rows": [{"cells": ["hall"], "menu": [DIM_ITEM, HOME_ITEM]}, {"call": "dim"}]},
    {"kind": "tabs", "pages": [{"name": "Lamp", "block": CALL_DATA}, {"name": "Again", "address": "home"}, {"name": "Log", "address": "log"}]},
    {"kind": "select", "options": [{"name": "Dim", "block": {"kind": "form", "call": "dim"}}, {"name": "Lamp", "block": CALL_DATA}]},
    {"kind": "message", "text": "Sold", "detail": {"kind": "form", "call": "dim"}},
    {"kind": "form", "call": "dim"},
    {"kind": "menu", "items": [DIM_ITEM, {"name": "Other", "call": "not-declared"}]}]
callAnswers = [callPart(accountName, "tier-client", "lamp", "home", {"line": "please-give", "blocks": CALL_BLOCKS, "entries": [{"id": "one", "name": "One", **DIM_ITEM, "values": {"level": 1}}]}, roleName) for accountName, roleName in (("ida", "role:bench"), ("hal", ""))]
check("who may make a call gets every button, page and form that leads to it, without a page of a call that is closed", callAnswers[0]["blocks"], [*CALL_BLOCKS[:2], {"kind": "tabs", "pages": CALL_BLOCKS[2]["pages"][:2]}, *CALL_BLOCKS[3:]])
check("anyone else gets none of them, and what is data stays", callAnswers[1]["blocks"], [
    {"kind": "record", "fields": [], "values": {}, "commands": [HOME_ITEM]},
    {"kind": "table", "columns": ["Lamp"], "rows": [{"cells": ["hall"], "menu": [HOME_ITEM]}, {"call": "dim"}]},
    {"kind": "tabs", "pages": CALL_BLOCKS[2]["pages"][:2]},
    {"kind": "select", "options": CALL_BLOCKS[3]["options"][1:]},
    {"kind": "message", "text": "Sold"},
    {"kind": "menu", "items": CALL_BLOCKS[6]["items"][1:]}])
check("what waits for a person stays without the call that opens it", callAnswers[1]["entries"], [{"id": "one", "name": "Dim"}])

homeAnswer = callPart("ada", "tier-contact", "gauge", "home", {"line": "$( touch x ) \" \\ '"})
check("a call gives the program the call, the tier held for the product, and the values as data", (homeAnswer["blocks"], homeAnswer["given"]["arguments"]["values"]), ([{"kind": "text", "text": "home tier-admin"}], {"line": "$( touch x ) \" \\ '"}))
check("a call that reads is not logged", logRows(), [])
check("a part the person may not open is refused as one that is not there", [callPart("ben", "tier-contact", "gauge", "home"), callPart("boss", "tier-owner", "nothing", "home"), callPart("boss", "tier-owner", "escape", "home")], [(1, "no such part")] * 3)
check("and so is a call, and nothing of it is logged", [callPart("hal", "tier-client", "gauge", "reset"), callPart("boss", "tier-owner", "gauge", "other"), logRows()], [(1, "the part has no such call")] * 2 + [[]])
callPart("hal", "tier-client", "gauge", "set")
check("a write is logged before and after, with who, in which role, what and the line of the part", logRows(), [["asked", "hal", "-", "gauge", "set", "-", "-"], ["done", "hal", "-", "gauge", "set", "-", "gauge set"]])
check("both lines have the moment it started", [rowData[1] == logRows(0)[0][0] for rowData in logRows(0)], [True, True])
logPlace = os.path.join(os.environ["MMDAPP"], ".local/temp/log-place")
logResult = subprocess.run(["bash", "-c", 'set -u ; . "$1" ; LocalToolsPartsLog done 2026-01-02T03:04:05Z "pat p" role:lighting - part "" "a word"', "rig", os.path.join(os.environ["MDLT_ORIGIN"], "myx/myx.distro-.local/sh-lib/parts/LocalTools.PartsLog.include")], env={**os.environ, "MMDAPP": logPlace}, capture_output=True, text=True)
logFiles = glob.glob(os.path.join(logPlace, ".local/parts/writes.*.log"))
check("the log takes the person and the role from its caller, with no frame of the Hub", (logResult.stderr, [open(logFile, encoding="utf-8").read().rstrip("\n").split("\t")[1:] for logFile in logFiles]), ("", [["2026-01-02T03:04:05Z", "done", "pat p", "role:lighting", "-", "part", "-", "a word"]]))
check("a refusal gives its reason, and is logged", (callPart("hal", "tier-client", "gauge", "set", {"line": "please-refuse"}), logRows()[-1:]), ((1, 'the gauge is "sealed"'), [["refused", "hal", "-", "gauge", "set", "-", "-"]]))
check("a program that breaks is a fault, and is logged", (callPart("hal", "tier-client", "gauge", "set", {"line": "please-break"})[0], logRows()[-1:]), (2, [["failed", "hal", "-", "gauge", "set", "-", "-"]]))


def askConsole(accountName, toolWords, valuesText="", **toolSettings):
    ## the arguments of the frame that the operation answers at the console of a login account, or the exit status and the last line of the reason
    runResult = subprocess.run(["bash", os.path.join(sys.argv[1], "sh-scripts/DistroAgentsTools.fn.sh"), *toolWords],
                               input=valuesText, env={**os.environ, "SUDO_USER": accountName, **toolSettings}, capture_output=True, text=True)
    if runResult.returncode != 0:
        return runResult.returncode, (runResult.stderr.strip().splitlines() or [""])[-1].split("⛔ ERROR: ")[-1]
    return json.loads(runResult.stdout)["arguments"]


GAUGE_SET, MEMBER_CALL = ["--part-call", "gauge", "set", "--from-stdin"], {"MDAT_SPAWN_AGENT": "keeper-x"}
ownerFrame, loggedBefore = askTool("parts-read", "boss", "tier-owner", {}), logRows()
check("at the console an account that no contact is named for, one that two are, and a member of the team get the parts of an owner", [askConsole("guest", ["--part-list"]), askConsole("shared-mac", ["--part-list"]), askConsole("pat-mac", ["--part-list"], **MEMBER_CALL)], [ownerFrame] * 3)
check("they call what reads", askConsole("guest", ["--part-call", "gauge", "home"]), {"blocks": [{"kind": "text", "text": "home tier-owner"}], "given": {"person": {"account": "tier:tier-owner", "name": "guest", "tier": "tier-owner", "keywords": [], "meta": [], "features": {}}, "role": "", "arguments": {"part": "gauge", "call": "home", "values": {}}}, "log": "gauge\tset"})
check("and nothing that writes, with the reason, and nothing of it is logged", [askConsole("guest", GAUGE_SET, "{}"), askConsole("shared-mac", GAUGE_SET, "{}"), askConsole("pat-mac", GAUGE_SET, "{}", **MEMBER_CALL), logRows()], [
    (1, "no contact, or more than one, is named for the account guest: the keyword login:guest names it"), (1, "no contact, or more than one, is named for the account shared-mac: the keyword login:shared-mac names it"), (1, "a member of the team only reads the parts of projects"), loggedBefore])
for sessionName in ("MDAT_SESSION_ID", "MDAT_SPAWN_SESSION_ID", "harnessSessionId", "CLAUDE_CODE_SESSION_ID"):
    check("a session that names no member reads as an owner does and writes nothing, whatever account it runs under: " + sessionName, [askConsole("pat-mac", toolWords, "{}", **{sessionName: "no-such-session"}) for toolWords in (["--part-list"], GAUGE_SET)] + [logRows()], [
        ownerFrame, (1, "this session names no member of the team, so the parts of projects only read here"), loggedBefore])
check("the one contact whose keyword names the account gets the parts they may open", askConsole("pat-mac", ["--part-list"]), askTool("parts-read", "pat", "tier-client", {}))
check("and writes under their name, with the values as data", askConsole("pat-mac", GAUGE_SET, '{"level": "low",\n"note": "$( touch x ) \\""}'), {"blocks": [{"kind": "text", "text": "set tier-client"}], "log": "gauge\tset", "given": {"person": {"account": "pat", "name": 'Pat "Console"', "tier": "tier-client", "keywords": ["role:lighting", "login:pat-mac", "feature:lamp-dim", "x:lamp:7"], "meta": [], "features": {}}, "role": "", "arguments": {"part": "gauge", "call": "set", "values": {"level": "low", "note": '$( touch x ) "'}}}})
check("which the log says, with the value of the subject", logRows()[len(loggedBefore):], [["asked", "pat", "-", "gauge", "set", "low", "-"], ["done", "pat", "-", "gauge", "set", "low", "gauge set"]])
check("an account whose contact is suspended has none, so nothing is written under that name", askConsole("sue-mac", GAUGE_SET, "{}"), (1, "no contact, or more than one, is named for the account sue-mac: the keyword login:sue-mac names it"))
check("a call that a rig client makes on the rig is that of its contact, whatever member it acts as, and is none before the proof", [askConsole("boss", ["--part-list"], MDAT_SESSION_ID=os.environ["RIG_LIVE_SESSION"], MDAT_RIG_ACTS_AS="keeper-x"), askConsole("boss", ["--part-list"], MDAT_SESSION_ID=os.environ["RIG_OPEN_SESSION"], MDAT_RIG_ACTS_AS="keeper-x")], [askTool("parts-read", "hal", "tier-client", {}), (1, "DistroAgentsTools --part-list: this connection of a rig client is not signed in")])
CALLER_ASK = 'MDSC_CMD=rig ; . "$1/harness/AgentsContext.UseAgentsTools.exec.include" && . "$1/rig/AgentsTools.PartsCaller.decl.include" && AgentsToolsPartsCaller --part-call askContact askName askTier askWhy || exit 1 ; printf "%s\\n" "$askContact" "$askName" "$askTier" "$askWhy"'


def askCaller(accountName, **toolSettings):
    ## contact, name, tier and why only a read, as the include says them of who calls, or the exit status and the last line of the reason
    runResult = subprocess.run(["bash", "-c", CALLER_ASK, "--part-call", os.path.join(sys.argv[1], "sh-lib")], env={**os.environ, "SUDO_USER": accountName, **toolSettings}, capture_output=True, text=True)
    return runResult.stdout.split("\n")[:4] if runResult.returncode == 0 else (runResult.returncode, (runResult.stderr.strip().splitlines() or [""])[-1].split("⛔ ERROR: ")[-1])


check("who calls is said by one include: the contact of the account, and for anyone else why they only read", [askCaller("pat-mac"), askCaller("guest"), askCaller("pat-mac", **MEMBER_CALL), askCaller("pat-mac", CLAUDE_CODE_SESSION_ID="no-such-session")], [
    ["pat", 'Pat "Console"', "tier-client", ""], ["", "guest", "tier-owner", "no contact, or more than one, is named for the account guest: the keyword login:guest names it"],
    ["", "keeper-x", "tier-owner", "a member of the team only reads the parts of projects"], ["", "pat-mac", "tier-owner", "this session names no member of the team, so the parts of projects only read here"]])
check("so is the contact of a rig client that is signed in, and one that is not is refused", [askCaller("boss", MDAT_SESSION_ID=os.environ["RIG_LIVE_SESSION"])[0], askCaller("boss", MDAT_SESSION_ID=os.environ["RIG_OPEN_SESSION"])], ["hal", (1, "rig --part-call: this connection of a rig client is not signed in")])
brokenOrigin = os.path.join(os.environ["MMDAPP"], ".local/temp/broken-origin")
brokenLib = os.path.join(brokenOrigin, "myx/myx.distro-agents/sh-lib")
for packageFolder in glob.glob(os.path.join(os.path.dirname(sys.argv[1]), "myx.distro-*")):
    shutil.copytree(packageFolder, os.path.join(brokenOrigin, "myx", os.path.basename(packageFolder)), ignore=shutil.ignore_patterns(".git", "sh-test", "skillset", "docs"))
brokenAnswers = {"none": askCaller("pat-mac", MDLT_ORIGIN=brokenOrigin)[0]}
for brokenFile, toolSettings in (("rig/AgentsTools.RigSession", {"MDAT_SESSION_ID": os.environ["RIG_LIVE_SESSION"]}), ("member/AgentsTools.ActingMemberCheck", {}), ("team-data/AgentsTools.TeamDataGate", {}),
                                 ("contacts/AgentsTools.ConsoleContact", {}), ("contacts/AgentsTools.ContactsRecord", {}), ("contacts/AgentsTools.ContactsTiers", {})):
    filePath = os.path.join(brokenLib, brokenFile + ".decl.include")
    with open(filePath, "w", encoding="utf-8") as brokenStream:
        brokenStream.write("return 1\n")
    brokenAnswers[brokenFile.split(".")[-1]] = askCaller("pat-mac", MDLT_ORIGIN=brokenOrigin, **toolSettings)[0]
    shutil.copy(os.path.join(sys.argv[1], "sh-lib", brokenFile + ".decl.include"), filePath)
check("a file that cannot be loaded refuses the caller, and never makes somebody of them", brokenAnswers, {"none": "pat", "RigSession": 1, "ActingMemberCheck": 1, "TeamDataGate": 1, "ConsoleContact": 1, "ContactsRecord": 1, "ContactsTiers": 1})
check("a workspace that keeps no contacts reads as an owner does, and writes nothing", [askConsole("pat-mac", ["--part-list"], MDAT_WORKSPACE_MODE="just-agents"), askConsole("pat-mac", GAUGE_SET, "{}", MDAT_WORKSPACE_MODE="just-agents")], [ownerFrame, (1, "this workspace keeps no contacts, so the parts of projects only read here")])
check("values that are no one JSON object are refused, and so is a name that holds more than a name", [askConsole("pat-mac", GAUGE_SET, valuesText) for valuesText in ('{}},"actor":{"account":"boss"},"x":{"y":{}', "[]", "")] + [askConsole("pat-mac", ["--part-call", 'gauge","call":"set', "home"])[0], askConsole("pat-mac", ["--part-call", "gauge"])[0], askConsole("pat-mac", ["--part-list", "gauge"])[0]], [(1, "DistroAgentsTools --part-call: the values are one JSON object")] * 3 + [1] * 3)

def refusedRun(toolWords, inputText, **toolSettings):
    ## the exit status, what stands on stdout, as data where it is JSON, and the last line of the reason
    runResult = subprocess.run(["bash", *toolWords], input=inputText, env={**os.environ, **toolSettings}, capture_output=True, text=True)
    try:
        outputData = json.loads(runResult.stdout)
    except ValueError:
        outputData = runResult.stdout
    return runResult.returncode, outputData, (runResult.stderr.strip().splitlines() or [""])[-1]


def partInput(accountName, partName, callName, partValues):
    return {"person": {"account": accountName, "name": accountName.title(), "tier": "tier-client"}, "role": "", "keywordRole": "", "arguments": {"part": partName, "call": callName, "values": partValues}}


def refusedPart(partName, callName, partValues):
    return refusedRun([os.path.join(rigFolder, "AgentsRigPortalTool.sh"), "part-call"], json.dumps(partInput("hal", partName, callName, partValues)))


def sayValues(saidData):
    return {"line": "please-say", "say": saidData}


LEVEL_REFUSAL = {"refusal": "not\nso", "fields": {"level": "too\n  high", "note": "", "code": 5}}
check("a refusal with fields gives both, one line each, without an empty reason or one that is no text", refusedPart("gauge", "home", sayValues(LEVEL_REFUSAL)), (1, {"refusal": "not so", "fields": {"level": "too high"}}, "level: too high; not so"))
check("fields alone are refused in general words, and named in their order", refusedPart("gauge", "home", sayValues({"fields": {"note": "too long", "level": "too high"}})), (1, {"refusal": "the values were not accepted", "fields": {"note": "too long", "level": "too high"}}, "note: too long; level: too high; the values were not accepted"))
check("a refusal alone is its own line", refusedPart("gauge", "home", sayValues({"refusal": "no sale"})), (1, {"refusal": "no sale", "fields": {}}, "no sale"))
check("a field the person may not see is in neither the object nor the line", refusedPart("lamp", "home", sayValues({"refusal": "no sale", "fields": {"price": "over 5", "Unit price": "under 5", "lamp": "unknown"}})), (1, {"refusal": "no sale", "fields": {"lamp": "unknown"}}, "lamp: unknown; no sale"))
check("where nothing is left the plain line stays", refusedPart("lamp", "home", sayValues({"fields": {"price": "over 5"}})), (1, "", "the plain reason"))
check("a refusal by a plain line, by broken JSON, by a list and by another object stays as it was", [refusedPart("gauge", "home", partValues) for partValues in ({"line": "please-refuse"}, {"line": "please-garble"}, sayValues(["level"]), sayValues({"level": "high"}))],
      [(1, "", 'the gauge is "sealed"'), (1, "", "the gauge is broken")] + [(1, "", "the plain reason")] * 2)


class ServicePeer:
    ## the peer of the service, with the frames it was sent
    def __init__(self):
        self.peerLock, self.sentUser, self.frameList = threading.Lock(), None, []

    def sendFrame(self, commandName, commandArguments, sequenceNumber=0):
        self.frameList.append((commandName, commandArguments, sequenceNumber))


def servedPart(callName, partValues):
    servicePeer = ServicePeer()
    serviceApi = types.SimpleNamespace(toolProgram=os.path.join(rigFolder, "AgentsRigPortalTool.sh"), wakeEvent=threading.Event(), followEvent=threading.Event())
    portalApi.PortalApi.runTool(serviceApi, servicePeer, 7, "part-call", partInput("hal", "gauge", callName, partValues), None)
    return servicePeer.frameList


check("the service sends the fields of a refusal beside its detail", servedPart("home", sayValues(LEVEL_REFUSAL)), [("notify-error", {"message": "part-call", "detail": "not so", "fields": {"level": "too high"}}, 7)])
check("and no fields where none is named, or the refusal is a plain line", [servedPart("home", partValues) for partValues in (sayValues({"refusal": "no sale"}), {"line": "please-refuse"})], [[("notify-error", {"message": "part-call", "detail": detailText}, 7)] for detailText in ("no sale", 'the gauge is "sealed"')])
check("the log line and the subject of an answer do not leave the rig", servedPart("set", {"line": "please-name"}), [("part-result", {"blocks": []}, 7)])

loggedBefore = logRows()
check("the console prints nothing for a refused call, and names each field in its error line", refusedRun([os.path.join(sys.argv[1], "sh-scripts/DistroAgentsTools.fn.sh"), *GAUGE_SET], json.dumps(sayValues({"refusal": "not so", "fields": {"level": "too high", "note": "too long"}})), SUDO_USER="pat-mac"),
      (1, "", "level: too high; note: too long; not so"))
callPart("hal", "tier-client", "gauge", "set", {"level": "high", "line": "please-refuse"})
callPart("hal", "tier-client", "gauge", "set", {"level": "low", "line": "please-name"})
check("the log has the value of the subject when asked and refused, and the one the answer names when done", [rowData for rowData in logRows()[len(loggedBefore):] if rowData[1] == "hal"],
      [["asked", "hal", "-", "gauge", "set", "high", "-"], ["refused", "hal", "-", "gauge", "set", "high", "-"], ["asked", "hal", "-", "gauge", "set", "low", "-"], ["done", "hal", "-", "gauge", "set", "the gauge 7", "named"]])
subjectRun = subprocess.run(["bash", os.path.join(rigFolder, "AgentsRigPortalTool.sh"), "parts-read"], input=json.dumps({"person": {"account": "boss", "tier": "tier-owner"}, "role": "", "arguments": {}}), capture_output=True, text=True)
check("a subject row with a wrong name or of a call that reads is passed over and named, and no frame shows one", ([logLine.split(": gauge: ")[1] for logLine in subjectRun.stderr.splitlines() if ": gauge: " in logLine and "subject" in logLine], "subject" in subjectRun.stdout),
      (["the subject of set names no field: passed over", "the call home reads, so it logs no subject: passed over"], False))

def formsRun(accountName):
    ## the fields of each described call of the part `forms`, and what the log says of its rows
    formsAnswer = subprocess.run(["bash", os.path.join(rigFolder, "AgentsRigPortalTool.sh"), "parts-read"], input=json.dumps({"person": {"account": accountName, "tier": "tier-client"}, "role": "", "arguments": {}}), capture_output=True, text=True)
    formsParts = [partData for partData in json.loads(formsAnswer.stdout)["arguments"]["parts"] if partData["id"] == "forms"]
    return ({callData["call"]: callData["fields"] for partData in formsParts for callData in partData["described"]},
            sorted(logLine.split(": forms: ")[1] for logLine in formsAnswer.stderr.splitlines() if ": forms: " in logLine))


def aField(fieldName, fieldKind, fieldLabel, fieldRequired=False, **fieldTraits):
    return {"name": fieldName, "kind": fieldKind, "label": fieldLabel, "required": fieldRequired, **fieldTraits}


FILL_FIELDS = [
    aField("mode", "choice", "Mode", True, options=[{"id": "on", "name": "On"}, {"id": "off", "name": 'Off "now"', "icon": "stop"}, {"id": "dim", "name": "Dim", "hint": "Half light", "icon": "run", "refusal": 'Not "yet"'}], shows="radio", value="off", hint='Pick "one"'),
    aField("tags", "several", "Tags", options=[{"id": "a.1", "name": "First"}, {"id": "b_2", "name": "Second"}]),
    aField("old", "choice", "Old", options=["low", "high"], shows="tabs"),
    aField("since", "day", "Since", value="2026-01-31", when={"field": "mode", "is": ["on"]}),
    aField("at", "clock", "At", value="08:30"),
    aField("who", "mail", "Who", value="a@example.test", max=80),
    aField("tel", "phone", "Phone", value="+372 5550000", max=20),
    aField("spot", "map", "Spot", hint="Where"),
    aField("amount", "number", "Amount", value=-0.5, min=-10, max=100, step=0.5, digits=2, unit='k"W'),
    aField("bad", "number", "Bad"),
    aField("note", "text", "Note", value="Hi", max=40),
    aField("body", "long", "Body", value='Long "text"'),
    aField("sure", "flag", "Sure", value=False, isOpen=True),
    aField("loud", "flag", "Loud", when={"field": "sure", "is": [True, False]}),
    aField("deep", "choice", "Deep", options=["yes", "no"], when={"field": "mode", "is": ["on", "dim"]}),
    aField("deeper", "text", "Deeper", when={"field": "deep", "is": ["yes"]}),
    aField("w3", "flag", "W")]
SAID_FIELDS = [
    aField("loud", "flag", "Loud", isOpen=True),
    aField("count", "number", "Count", True, min=1, unit="x"),
    aField("mode", "choice", "Mode", options=["one", "two"], value="two", when={"field": "loud", "is": [False]})]
FORMS_OPTIONS = ["on of mode of fill", "-bad of mode of fill", "nameless of mode of fill", "mid of old of fill", ".x of empty of fill", "x of spot of fill", "x of nowhere of fill", "three of mode of said"]
FORMS_TRAITS = ["value of tags", "shows of tags", "value of old", "shows of old", "min of since", "value of spot", "value of bad", "min of bad", "max of bad", "step of bad", "digits of bad", "unit of bad", "open of bad", "colour of bad", "hint of nowhere", "hint of note", "min of note", "max of body", "value of loud", "open of loud"]
FORMS_LOG = sorted(["the option %s is not declared right: passed over" % rowText for rowText in FORMS_OPTIONS]
                   + ["the trait %s of fill is not declared right: passed over" % rowText for rowText in FORMS_TRAITS]
                   + ["the condition of w%d of fill is not declared right: the field is passed over" % fieldNumber for fieldNumber in (1, 2, 4, 5, 6, 7, 9, 10, 11)]
                   + ["a second condition of w8 of fill: the field is passed over", "the field empty of fill has no option: passed over"])

formsFields, formsLog = formsRun("fay")
## compared as text, so a number is no boolean and a whole one no fraction
check("every kind, option, trait and condition of a part reaches the frame", json.dumps(formsFields.get("fill"), sort_keys=True), json.dumps(FILL_FIELDS, sort_keys=True))
check("so do those on the fields of a syntax line", json.dumps(formsFields.get("said"), sort_keys=True), json.dumps(SAID_FIELDS, sort_keys=True))
check("each row that is turned away is said, once", formsLog, FORMS_LOG)
check("a field that shows by a field cut for the person is cut as well, however long the chain", [fieldData["name"] for fieldData in formsRun("gus")[0].get("fill", [])], ["tags", "old", "at", "who", "tel", "spot", "amount", "bad", "note", "body", "sure", "loud", "w3"])
check("and a value for it is refused", [callPart("gus", "tier-client", "forms", "fill", {fieldName: "x"}) for fieldName in ("since", "deep", "deeper")], [(1, "the call has no such field: %s" % fieldName) for fieldName in ("since", "deep", "deeper")])

declareFile = os.path.join(sourceFolder, "web-two/project.inf")
with open(declareFile, encoding="utf-8") as declareStream:
    declareText = declareStream.read()
with open(declareFile, "w", encoding="utf-8") as declareStream:
    declareStream.write(declareText.replace("magic-team:part:meter:data/portal", ""))
## source ingest makes the whole index anew
indexFolder = os.path.join(os.environ["MMDAPP"], ".local/system-index")
shutil.rmtree(indexFolder)
os.mkdir(indexFolder)
check("a part is gone with its declaration alone, once ingest has run", (partsOf("hal", "tier-client"), callPart("hal", "tier-client", "meter", "home")), ({**GAUGE, **NOTES, **LAMP}, (1, "no such part")))

hangProgram = os.path.join(os.environ["MMDAPP"], ".local/temp/hang.sh")
with open(hangProgram, "w", encoding="utf-8") as hangStream:
    hangStream.write("sleep 12 &\nsleep 12\n")
startMoment = time.time()
try:
    portalApi.runProgram([hangProgram], {}, 1)
    hangAnswer = "an answer"
except portalApi.ApiFault as faultError:
    hangAnswer = str(faultError)
check("a program that hangs is ended at the limit with what it started", (hangAnswer, time.time() - startMoment < 5), ("no answer in 1 seconds", True))

KEPT_NAMES = {"PATH", "HOME", "USER", "LOGNAME", "SHELL", "TMPDIR", "LANG", "LC_ALL", "MMDAPP", "MDLT_ORIGIN"}
envNames = set(callPart("hal", "tier-client", "gauge", "home", {"line": "please-env"})["names"].split())
## the last four are what bash sets by itself
check("the program gets the short list of settings alone, not what else the caller has exported", ("MDAT_DATA_ROOT" in os.environ, "MDAT_DATA_ROOT" in envNames, "MMDAPP" in envNames, sorted(envNames - KEPT_NAMES - {"PWD", "OLDPWD", "SHLVL", "_"})), (True, False, True, []))


def boundedPart(callName, partValues):
    ## the exit status, stdout and the last line of the reason; everything it started is ended where it does not end in 8 seconds
    runProcess = subprocess.Popen(["bash", os.path.join(rigFolder, "AgentsRigPortalTool.sh"), "part-call"], stdin=subprocess.PIPE, stdout=subprocess.PIPE, stderr=subprocess.PIPE, text=True, start_new_session=True)
    try:
        outputText, errorText = runProcess.communicate(json.dumps(partInput("hal", "gauge", callName, partValues)), timeout=8)
    except subprocess.TimeoutExpired:
        os.killpg(runProcess.pid, signal.SIGKILL)
        runProcess.communicate()
        return "no end in 8 seconds"
    return runProcess.returncode, outputText[:100], (errorText.strip().splitlines() or [""])[-1]


TOO_MUCH = (2, "", "the part answered more than 4194304 bytes")
check("a program that prints without end is a fault at the limit, and nothing of it goes out", boundedPart("home", {"line": "please-flood"}), TOO_MUCH)
loggedBefore = logRows()
check("so is a write of that kind, which the log says failed", (boundedPart("set", {"line": "please-flood"}), [rowData[0] for rowData in logRows()[len(loggedBefore):]]), (TOO_MUCH, ["asked", "failed"]))
check("one byte past the limit is too much", boundedPart("home", {"line": "please-fill", "size": 4194305}), TOO_MUCH)
fullAnswer = callPart("hal", "tier-client", "gauge", "home", {"line": "please-fill", "size": 4194304})
check("an answer of exactly the limit comes through whole", len(fullAnswer["pad"]) if isinstance(fullAnswer, dict) else fullAnswer, 4194304 - 22)
linedRun = subprocess.run(["bash", os.path.join(rigFolder, "AgentsRigPortalTool.sh"), "part-call"], input=json.dumps(partInput("hal", "gauge", "home", {"line": "please-fill", "size": 30, "lines": 3})), capture_output=True, text=True)
check("empty lines after an answer do not reach the frame", linedRun.stdout, '{"command":"part-result","arguments":{"blocks":[],"pad":"xxxxxxxx"}}\n')
check("a refusal with an answer is still a refusal with its reason", refusedPart("gauge", "home", sayValues({"refusal": "no sale"})), (1, {"refusal": "no sale", "fields": {}}, "no sale"))


def servedDetails(callCount, partValues):
    ## that many calls of the service at once, and what each was answered with
    detailList = []
    callThreads = [threading.Thread(target=lambda: detailList.append(servedPart("home", partValues)[0][1].get("detail", "answered"))) for callNumber in range(callCount)]
    for callThread in callThreads:
        callThread.start()
    return callThreads, detailList


def waitingParts():
    return len(glob.glob(os.path.join(os.environ["MMDAPP"], ".local/temp/part-waits.*")))


def endedDetails(callThreads, detailList):
    for callThread in callThreads:
        callThread.join()
    return detailList


partSeconds = portalApi.PART_SECONDS
brokenDetails = endedDetails(*servedDetails(8, {"line": "please-break"}))
portalApi.PART_SECONDS = 1
lateDetails = endedDetails(*servedDetails(8, {"line": "please-wait"}))
portalApi.PART_SECONDS = partSeconds
check("eight calls that end with a fault, and eight at the time limit", (brokenDetails, lateDetails), (["the rig could not answer"] * 8, ["no answer in 1 seconds"] * 8))
for waitFile in glob.glob(os.path.join(os.environ["MMDAPP"], ".local/temp/part-waits.*")):
    os.remove(waitFile)
nineThreads, nineDetails = servedDetails(9, {"line": "please-wait"})
waitLimit = time.time() + 12
while waitingParts() < 8 and time.time() < waitLimit:
    time.sleep(0.1)
time.sleep(2)
togetherCount = waitingParts()
portalApi.PART_SECONDS = 1
tenthDetails = endedDetails(*servedDetails(1, {"line": "please-wait"}))
portalApi.PART_SECONDS = partSeconds
with open(os.path.join(os.environ["MMDAPP"], ".local/temp/part-goes"), "w", encoding="utf-8"):
    pass
endedDetails(nineThreads, nineDetails)
check("after them eight of nine calls run together, and the ninth starts once one has ended", (togetherCount, waitingParts(), nineDetails), (8, 9, ["answered"] * 9))
check("a call that finds no free place in time is a fault", tenthDetails, ["the parts are busy"])

moanRun = subprocess.run(["bash", os.path.join(rigFolder, "AgentsRigPortalTool.sh"), "part-call"], input=json.dumps(partInput("hal", "gauge", "home", {"line": "please-moan"})), capture_output=True, text=True)
check("of a long error text the end alone is kept, with the reason in its last line", (moanRun.returncode, len(moanRun.stderr) < 20000, moanRun.stderr.strip().splitlines()[-1]), (1, True, "the last reason"))


def hangingChild():
    ## whether the child of the hanging part still runs a moment later. One that was never started is told apart
    hangFile = os.path.join(os.environ["MMDAPP"], ".local/temp/part-hangs")
    if not os.path.exists(hangFile):
        return "never started"
    with open(hangFile, encoding="utf-8") as hangStream:
        childNumber = int(hangStream.read())
    os.remove(hangFile)
    time.sleep(1)
    try:
        os.kill(childNumber, 0)
    except ProcessLookupError:
        return "ended"
    os.kill(childNumber, signal.SIGKILL)
    return "still runs"


portalApi.PART_SECONDS = 3
check("at the limit of the service all that the part started ends with it", (endedDetails(*servedDetails(1, {"line": "please-hang"})), hangingChild()), (["no answer in 3 seconds"], "ended"))
portalApi.PART_SECONDS = partSeconds
consoleStart = time.time()
consoleAnswer = askConsole("pat-mac", GAUGE_SET, '{"level":"high","line":"please-hang"}')
check("at the console a part has 20 seconds too, and all that it started ends with it", (consoleAnswer, time.time() - consoleStart < 35, hangingChild()), ((2, "the part gave no answer in 20 seconds"), True, "ended"))

print("%d PASS, %d FAIL" % (caseCounts["PASS"], caseCounts["FAIL"]))
sys.exit(1 if caseCounts["FAIL"] else 0)
