#!/usr/bin/env python3
## AgentsRigPortalSearchCheck.py <package> -- the cases of AgentsRigPortalSearchCheck.test.sh, which makes the scratch workspace. One line a case, and exit 1 with any failed.

import json
import os
import subprocess
import sys

toolProgram = os.path.join(sys.argv[1], "sh-lib/rig/AgentsRigPortalTool.sh")
caseCounts = {"PASS": 0, "FAIL": 0}


def check(caseText, gotValue, wantValue):
    caseWord = "PASS" if gotValue == wantValue else "FAIL"
    caseCounts[caseWord] += 1
    print("  %s  %s" % (caseWord, caseText) + ("" if caseWord == "PASS" else "\n        got:  %r\n        want: %r" % (gotValue, wantValue)), flush=True)


def search(accountName, tierName, queryText, roleName=""):
    ## the arguments of the frame, or the exit status and the reason of a refusal
    runResult = subprocess.run(["bash", toolProgram, "knowledge-search"], input=json.dumps({"person": {"account": accountName, "tier": tierName}, "role": roleName, "arguments": {"query": queryText}}), capture_output=True, text=True)
    if runResult.returncode != 0:
        return runResult.returncode, (runResult.stderr.strip().splitlines() or [""])[-1]
    frameData = json.loads(runResult.stdout)
    if frameData["command"] != "knowledge-found":
        sys.exit("⛔ ERROR: no answer of the search: %r" % frameData)
    return frameData["arguments"]


def sourcesOf(foundData):
    return sorted(entryData["source"].replace("source/farm/", "") for entryData in foundData["entries"]) if isinstance(foundData, dict) else foundData


def documentsOf(*projectNames):
    return sorted("%s/%s" % (projectName, fileName) for projectName in projectNames for fileName in ("README.md", "docs/manual.md"))


ownerSources = sourcesOf(search("boss", "tier-owner", "quokka"))
check("the owner finds every document, the team's own too", [sourceName for sourceName in ownerSources if sourceName.startswith(("web-", "util."))],
      sorted(documentsOf("web-none", "web-one", "web-two") + ["web-none/MAGIC.md", "web-one/MAGIC.md", "web-two/MAGIC.md", "util.repository-farm/README.md"]))
check("and the board and the vault", [len([sourceName for sourceName in ownerSources if folderName in sourceName]) for folderName in ("task-20260101T0000Z-quokka", "epic-blueprint-20260101T0000Z-quokka")], [1, 1])
foundEntry = next(entryData for entryData in search("boss", "tier-owner", "quokka night")["entries"] if entryData["source"].endswith("web-one/README.md"))
check("a find names its section and shows its text, quotes whole", (foundEntry["section"], 'The quokka of "web-one" restarts at night.' in foundEntry["snippet"]), ("Order", True))
check("every word must stand in it", sourcesOf(search("boss", "tier-owner", "quokka renewed")), sorted("%s/docs/manual.md" % projectName for projectName in ("web-none", "web-one", "web-two")))
check("an owner who acts in one product finds in that product", sourcesOf(search("boss", "tier-owner", "quokka", "product:rmm2")), sorted(documentsOf("web-one") + ["web-one/MAGIC.md"]))

check("a client of one product finds its documents alone, and none of the team's own", sourcesOf(search("ada", "tier-contact", "quokka")), documentsOf("web-one"))
check("a client of the team finds in every product, and in no project without one", sourcesOf(search("hal", "tier-client", "quokka")), documentsOf("web-one", "web-two"))
check("in the role of one product, in that one", sourcesOf(search("hal", "tier-client", "quokka", "product:zeta")), documentsOf("web-two"))
check("a lower tier for a product counts before the team tier", sourcesOf(search("gil", "tier-client", "quokka")), documentsOf("web-two"))
benFound = search("ben", "tier-contact", "quokka")
check("a contact with no product finds nothing, and is not told that there is more", (benFound["entries"], benFound["more"]), ([], False))
check("nor does a person nobody recorded", search("stranger", "tier-moot", "quokka")["entries"], [])

check("the answer names what was asked, quotes whole", search("ada", "tier-contact", 'quo"kka \\ x')["query"], 'quo"kka \\ x')
check("a word that looks like an option is a word", sourcesOf(search("ada", "tier-contact", "quokka --add-vault-items")), [])
check("too short, too long and two lines are refused", [search("ada", "tier-contact", queryText) for queryText in ("qu", "q" * 201, "quokka\nnight")],
      [(1, "the search takes 3 to 200 characters"), (1, "the search takes 3 to 200 characters"), (1, "the search is one line")])

print("%d PASS, %d FAIL" % (caseCounts["PASS"], caseCounts["FAIL"]))
sys.exit(1 if caseCounts["FAIL"] else 0)
