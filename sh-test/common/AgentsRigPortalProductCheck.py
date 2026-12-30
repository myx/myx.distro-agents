#!/usr/bin/env python3
## AgentsRigPortalProductCheck.py <package> <rig folder> -- the cases of AgentsRigPortalProductCheck.test.sh, which makes the scratch rig. One line a case, and exit 1 with any failed.

import json
import os
import subprocess
import sys

packageRoot, scratchFolder = sys.argv[1], sys.argv[2]
caseCounts = {"PASS": 0, "FAIL": 0}


def check(caseText, gotValue, wantValue):
    caseWord = "PASS" if gotValue == wantValue else "FAIL"
    caseCounts[caseWord] += 1
    print("  %s  %s" % (caseWord, caseText) + ("" if caseWord == "PASS" else "\n        got:  %r\n        want: %r" % (gotValue, wantValue)), flush=True)


def askTool(commandName, accountName, tierName, roleName="", **askArguments):
    ## the arguments of the answer, or its exit and the reason
    runResult = subprocess.run(["bash", os.path.join(packageRoot, "sh-lib/rig/AgentsRigPortalTool.sh"), commandName],
                               input=json.dumps({"person": {"account": accountName, "tier": tierName}, "role": roleName, "arguments": askArguments}), capture_output=True, text=True)
    if runResult.returncode != 0:
        return runResult.returncode, (runResult.stderr.strip().splitlines() or [""])[-1]
    frameData = json.loads(runResult.stdout)
    return dict(frameData["arguments"], command=frameData["command"])


def countsOf(cardData):
    return cardData.get("counts") if isinstance(cardData, dict) else cardData


WORK_COUNTS = {"dispatch": [{"state": "backlog", "count": 1}, {"state": "blocked", "count": 2}, {"state": "running", "count": 1}], "sessions": 2, "stuck": 5}
countPath = os.path.join(scratchFolder, "map.count")
open(countPath, "w").close()
ownerCard = askTool("product-read", "boss", "tier-owner", group="product:rmm2")
with open(countPath, encoding="utf-8") as countStream:
    check("the product map is built once", len(countStream.readlines()), 1)
ownerCounts = countsOf(ownerCard)
if isinstance(ownerCounts, dict):
    ownerCounts["dispatch"].sort(key=lambda stateData: stateData["state"])
    ownerCard["people"] = sorted(ownerCard.get("people", []), key=lambda personData: personData["account"])
check("the card of a product: its facts, the addresses of a site that is set, a key alone where none is, and its counts", ownerCard,
      {"command": "product-card", "id": "product:rmm2", "name": "Remote \"manager\"", "summary": "Looks after routers", "projects": ["myx/proj.one"],
       "tracker": [{"key": "RMM", "address": "https://acme.example.invalid/browse/RMM"}, {"key": "OPS", "address": "https://acme.example.invalid/browse/OPS"}],
       "wiki": [{"key": "RMMDOC", "address": ""}], "counts": WORK_COUNTS,
       "people": [{"account": "ada", "name": "Ada Scoped", "tier": "tier-client", "note": ""}, {"account": "boss", "name": "The Owner", "tier": "tier-owner", "note": ""},
                  {"account": "sue", "name": "Sue Pended", "tier": "tier-admin", "note": "suspended"}]})
adaBoard, adaStuck = [askTool(commandName, "ada", "tier-client", "product:rmm2") for commandName in ("dispatch-read", "stuck-read")]
rigModel = json.loads(subprocess.run(["bash", os.path.join(packageRoot, "sh-lib/rig/AgentsRigPortalModel.sh")], capture_output=True, text=True).stdout)
modelLinks = rigModel["links"]
check("the people of a product are those the page has of it, by the same rule", sorted((personData["account"], personData["tier"], personData["note"]) for personData in ownerCard.get("people", [])),
      sorted((memberData["account"], memberData["tier"], memberData["note"]) for memberData in rigModel["members"] if memberData["group"] == "product:rmm2" and memberData["kind"] == "contact"))
listedCounts = [len(adaBoard["items"]), sorted(linkData["device"] for linkData in modelLinks if linkData["group"] == "product:rmm2"), len(adaStuck["items"])]
check("the lists in the role of the product, and the sessions the page has of it", listedCounts, [4, ["s-one", "s-two"], WORK_COUNTS["stuck"]])
adaCounts = countsOf(askTool("product-read", "ada", "tier-client", "product:rmm2", group="product:rmm2"))
if isinstance(adaCounts, dict):
    adaCounts["dispatch"].sort(key=lambda stateData: stateData["state"])
check("a client of the product has the same counts", adaCounts, WORK_COUNTS)
conCard = askTool("product-read", "con", "tier-contact", group="product:rmm2")
check("who holds less than a client of it has its facts, and neither a count nor a name", (conCard["summary"], conCard["counts"], conCard.get("people")) if isinstance(conCard, dict) else conCard, ("Looks after routers", {}, []))
zetaCard = askTool("product-read", "boss", "tier-owner", group="product:zeta")
check("a product with nothing recorded has empty fields, and only its own work is counted", zetaCard,
      {"command": "product-card", "id": "product:zeta", "name": "Zeta", "summary": "", "projects": [], "tracker": [], "wiki": [],
       "counts": {"dispatch": [{"state": "blocked", "count": 1}], "sessions": 1, "stuck": 2},
       "people": [{"account": "boss", "name": "The Owner", "tier": "tier-owner", "note": ""}]})
check("what is no product is refused, with one reason", [askTool("product-read", "boss", "tier-owner", group=groupName) for groupName in ("", "workspace", "organisation:acme", "product:", "product:none", "product:rmm", "product:-x", "product:../x")],
      [(1, "no such product")] * 8)

print("%d passed, %d failed" % (caseCounts["PASS"], caseCounts["FAIL"]))
sys.exit(1 if caseCounts["FAIL"] else 0)
