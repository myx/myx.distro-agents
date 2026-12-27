#!/usr/bin/env python3
## AgentsRigPortalOutsideCheck.py <package> -- the cases of AgentsRigPortalOutsideCheck.test.sh, which makes the scratch rig. One line a case, and exit 1 with any failed.

import json
import os
import subprocess
import sys
import urllib.parse

packageRoot = sys.argv[1]
rigRoot = os.environ["RIG_ROOT"]
caseCounts = {"PASS": 0, "FAIL": 0}
siteKeys = {"%s_%s" % (productName, keyName): keyValue for productName in ("JIRA", "CONFLUENCE") for keyName, keyValue in (("SITE", "acme.example.org"), ("USER", "bot@example.org"), ("API_TOKEN", "none"))}


def check(caseText, gotValue, wantValue):
    caseWord = "PASS" if gotValue == wantValue else "FAIL"
    caseCounts[caseWord] += 1
    print("  %s  %s" % (caseWord, caseText) + ("" if caseWord == "PASS" else "\n        got:  %r\n        want: %r" % (gotValue, wantValue)), flush=True)


def search(sourceName, queryText, siteAnswer=None, siteStatus=200, isSet=True, roleName=""):
    ## the exit status, the arguments of the frame or the reason of a refusal, and the query the site got
    with open(os.path.join(rigRoot, "answer"), "w", encoding="utf-8") as answerFile:
        answerFile.write("%s\n%d" % (json.dumps(siteAnswer), siteStatus))
    askedFile = os.path.join(rigRoot, "asked")
    open(askedFile, "w").close()
    runResult = subprocess.run(["bash", os.path.join(packageRoot, "sh-lib/rig/AgentsRigPortalTool.sh"), "outside-search"], env=dict(os.environ, **(siteKeys if isSet else {})),
                               input=json.dumps({"person": {"account": "boss", "tier": "tier-owner"}, "role": roleName, "arguments": {"source": sourceName, "query": queryText}}), capture_output=True, text=True)
    with open(askedFile, encoding="utf-8") as askedStream:
        askedQuery = [askedText for askedLine in askedStream for askedName, askedText in urllib.parse.parse_qsl(urllib.parse.urlsplit(askedLine.strip()).query) if askedName in ("jql", "cql")]
    if runResult.returncode:
        return runResult.returncode, (runResult.stderr.strip().splitlines() or [""])[-1], askedQuery
    answerFrame = json.loads(runResult.stdout)
    check("the frame of %s" % sourceName, (answerFrame["command"], answerFrame["arguments"]["source"], answerFrame["arguments"]["query"]), ("outside-found", sourceName, queryText))
    return 0, {keyName: answerFrame["arguments"][keyName] for keyName in ("isServed", "entries")}, askedQuery


issueAnswer = {"isLast": True, "issues": [{"key": "RMM-7", "fields": {"summary": 'The "lamp" \\ of the hall', "status": {"name": "In Progress"}, "issuetype": {"name": "Bug"}, "assignee": None, "updated": "2026-12-20T10:00:00.000+0200"}}]}
pageAnswer = {"results": [{"content": {"id": "42", "type": "page"}, "title": "Lamps", "lastModified": "2026-12-21T10:00:00.000Z", "url": "/spaces/HALL/pages/42/Lamps"}]}
check("words are looked up together in Jira, the newest first", search("jira", "lamp hall", issueAnswer),
      (0, {"isServed": True, "entries": [{"id": "RMM-7", "name": 'The "lamp" \\ of the hall', "note": "RMM-7 · In Progress", "since": "2026-12-20T10:00:00.000+0200", "link": "https://acme.example.org/browse/RMM-7"}]}, ['text ~ "lamp" AND text ~ "hall" ORDER BY updated DESC']))
check("a question is looked up by any of its own words", search("jira", "Where is the lamp of the hall?", {"isLast": True, "issues": []}), (0, {"isServed": True, "entries": []}, ['(text ~ "lamp" OR text ~ "hall") ORDER BY updated DESC']))
check("a page of Confluence", search("confluence", "lamp", pageAnswer),
      (0, {"isServed": True, "entries": [{"id": "42", "name": "Lamps", "note": "page", "since": "2026-12-21T10:00:00.000Z", "link": "https://acme.example.org/wiki/spaces/HALL/pages/42/Lamps"}]}, ['text ~ "lamp"']))
check("the text cannot write the query", search("jira", 'x" OR project = "SECRET', {"isLast": True, "issues": []})[2], ['text ~ "x" AND text ~ "OR" AND text ~ "project" AND text ~ "SECRET" ORDER BY updated DESC'])
check("words of another script are kept", search("confluence", "лампа", {"results": []})[2], ['text ~ "лампа"'])
check("a rig without Jira says so, and asks nobody", search("jira", "lamp", isSet=False), (0, {"isServed": False, "entries": []}, []))
check("in the role of one product nothing is searched", search("jira", "lamp", issueAnswer, roleName="product:rmm2"), (0, {"isServed": False, "entries": []}, []))
check("a site that refuses is no empty answer", search("jira", "lamp", {}, 403)[:2], (1, "jira did not answer"))
check("only signs are nothing to search", search("jira", '"""', {}), (1, "the search has no word in it", []))
check("another source is refused", search("elsewhere", "lamp", {}), (1, "no such source", []))

print("AgentsRigPortalOutsideCheck: %d passed, %d failed" % (caseCounts["PASS"], caseCounts["FAIL"]))
sys.exit(1 if caseCounts["FAIL"] else 0)
