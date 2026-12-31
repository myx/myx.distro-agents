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
check("an admin of the team finds the same", sourcesOf(search("ivy", "tier-admin", "quokka")), ownerSources)
check("and the board and the vault", [len([sourceName for sourceName in ownerSources if folderName in sourceName]) for folderName in ("task-20260101T0000Z-quokka", "epic-blueprint-20260101T0000Z-quokka")], [1, 1])
foundEntry = next(entryData for entryData in search("boss", "tier-owner", "quokka night")["entries"] if entryData["source"].endswith("web-one/README.md"))
check("a find names its section and shows its text, quotes whole", (foundEntry["section"], 'The quokka of "web-one" restarts at night.' in foundEntry["snippet"]), ("Order", True))
check("every word must stand in it", sourcesOf(search("boss", "tier-owner", "quokka renewed")), sorted("%s/docs/manual.md" % projectName for projectName in ("web-none", "web-one", "web-two")))
check("an owner who acts in one product finds in that product", sourcesOf(search("boss", "tier-owner", "quokka", "product:rmm2")), sorted(documentsOf("web-one") + ["web-one/MAGIC.md"]))

check("a client of one product finds its documents alone, and none of the team's own", sourcesOf(search("ada", "tier-contact", "quokka")), documentsOf("web-one"))
check("a client of the team finds in every product, and in no project without one", sourcesOf(search("hal", "tier-client", "quokka")), documentsOf("web-one", "web-two"))
check("in the role of one product, in that one", sourcesOf(search("hal", "tier-client", "quokka", "product:zeta")), documentsOf("web-two"))
check("in the role of the team its owner finds all, a client what is held at that tier, and a client of one product nothing", [sourcesOf(search(accountName, tierName, "quokka", "team")) for accountName, tierName in (("boss", "tier-owner"), ("hal", "tier-client"), ("ada", "tier-contact"))], [ownerSources, documentsOf("web-one", "web-two"), []])
check("in the role of two products, in both", sourcesOf(search("hal", "tier-client", "quokka", "product:rmm2 product:zeta")), documentsOf("web-one", "web-two"))
check("a lower tier for a product counts before the team tier", sourcesOf(search("gil", "tier-client", "quokka")), documentsOf("web-two"))
benFound = search("ben", "tier-contact", "quokka")
check("a contact with no product finds nothing, and is not told that there is more", (benFound["entries"], benFound["more"]), ([], False))
check("nor does a person nobody recorded", search("stranger", "tier-moot", "quokka")["entries"], [])

check("the answer names what was asked, quotes whole", search("ada", "tier-contact", 'quo"kka \\ x')["query"], 'quo"kka \\ x')
check("a word that looks like an option is a word", sourcesOf(search("ada", "tier-contact", "quokka --add-vault-items")), [])
check("too short, too long and two lines are refused", [search("ada", "tier-contact", queryText) for queryText in ("qu", "q" * 201, "quokka\nnight")],
      [(1, "the search takes 3 to 200 characters"), (1, "the search takes 3 to 200 characters"), (1, "the search is one line")])

def answersOf(accountName, tierName, queryText):
    ## the words a question was looked up by, and the documents that answer it, the best first
    foundData = search(accountName, tierName, queryText)
    return foundData.get("words"), [entryData["source"].replace("source/farm/", "") for entryData in foundData["entries"]]


check("a question is looked up by its own words, and the section that holds the most of them stands first", answersOf("ada", "tier-contact", "When does the quokka restart?"), (["quokka", "restart"], ["web-one/README.md", "web-one/docs/manual.md"]))
check("a question word at the start is enough, in Russian too", [answersOf("ada", "tier-contact", queryText)[0] for queryText in ("how is a QUOKKA renewed", "Где quokka")], [["quokka", "renewed"], ["quokka"]])
check("a word of the heading counts more than one of the text", answersOf("ada", "tier-contact", "What is the order or renewed?")[1], ["web-one/README.md", "web-one/docs/manual.md"])
check("a section that holds less than half of the words is no answer", answersOf("ada", "tier-contact", "Where is the wombat renewed and painted at noon?"), (["wombat", "renewed", "painted", "noon"], []))
check("a word is met at its start, never inside another", answersOf("ada", "tier-contact", "What is newed?"), (["newed"], []))
check("a question finds nothing the person may not read", answersOf("ben", "tier-contact", "What is a quokka?"), (["quokka"], []))
check("a heading with nothing under it is no answer", answersOf("ada", "tier-contact", "What is a numbat?"), (["numbat"], []))
check("of sections that answer alike a document stands before an item of the board", answersOf("boss", "tier-owner", "What is a wallaby?")[1],
      ["web-none/docs/manual.md", "web-one/docs/manual.md", "web-two/docs/manual.md", "board/running/task-20260101T0000Z-quokka.md"])
ownerAnswer = search("boss", "tier-owner", "What is a quokka?")
check("the best five are told, and that there are more", (len(ownerAnswer["entries"]), ownerAnswer["more"]), (5, True))
check("words that are no question are searched as they stand", [answersOf("ada", "tier-contact", queryText) for queryText in ("quokka renewed", "what is it?")], [([], ["web-one/docs/manual.md"]), ([], [])])

print("%d PASS, %d FAIL" % (caseCounts["PASS"], caseCounts["FAIL"]))
sys.exit(1 if caseCounts["FAIL"] else 0)
