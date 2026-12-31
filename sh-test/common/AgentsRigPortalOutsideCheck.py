#!/usr/bin/env python3
## AgentsRigPortalOutsideCheck.py <package> -- the cases of AgentsRigPortalOutsideCheck.test.sh, which makes the scratch rig. One line a case, and exit 1 with any failed.

import base64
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


def askSite(commandName, commandArguments, siteAnswer, siteStatus, isSet, roleName):
    ## the exit status, the frame or the reason of a refusal, and the parts of each address the site got
    with open(os.path.join(rigRoot, "answer"), "w", encoding="utf-8") as answerFile:
        answerFile.write("%s\n%d" % (json.dumps(siteAnswer), siteStatus))
    askedFile = os.path.join(rigRoot, "asked")
    open(askedFile, "w").close()
    runResult = subprocess.run(["bash", os.path.join(packageRoot, "sh-lib/rig/AgentsRigPortalTool.sh"), commandName], env=dict(os.environ, **(siteKeys if isSet else {})),
                               input=json.dumps({"person": {"account": "boss", "tier": "tier-owner"}, "role": roleName, "arguments": commandArguments}), capture_output=True, text=True)
    with open(askedFile, encoding="utf-8") as askedStream:
        askedAddresses = [urllib.parse.urlsplit(askedLine.strip()) for askedLine in askedStream]
    return runResult.returncode, (runResult.stderr.strip().splitlines() or [""])[-1] if runResult.returncode else json.loads(runResult.stdout), askedAddresses


def search(sourceName, queryText, siteAnswer=None, siteStatus=200, isSet=True, roleName=""):
    runStatus, shownAnswer, askedAddresses = askSite("outside-search", {"source": sourceName, "query": queryText}, siteAnswer, siteStatus, isSet, roleName)
    if not runStatus:
        check("the frame of %s" % sourceName, (shownAnswer["command"], shownAnswer["arguments"]["source"], shownAnswer["arguments"]["query"]), ("outside-found", sourceName, queryText))
        shownAnswer = {keyName: shownAnswer["arguments"][keyName] for keyName in ("isServed", "entries")}
    return runStatus, shownAnswer, [askedText for askedAddress in askedAddresses for askedName, askedText in urllib.parse.parse_qsl(askedAddress.query) if askedName in ("jql", "cql")]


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


def readDocument(sourceName, documentId, siteAnswer=None, siteStatus=200, isSet=True, roleName=""):
    runStatus, shownAnswer, askedAddresses = askSite("outside-read", {"source": sourceName, "id": documentId}, siteAnswer, siteStatus, isSet, roleName)
    if not runStatus:
        check("the frame of a document of %s" % sourceName, shownAnswer["command"], "outside-document")
        shownAnswer = shownAnswer["arguments"]
    return runStatus, shownAnswer, [askedAddress.path for askedAddress in askedAddresses]


def pageAnswerOf(storageText):
    return readDocument("confluence", "42", {"id": "42", "title": "Lamps", "version": {"number": 7, "createdAt": "2026-12-21T10:00:00.000Z"}, "body": {"storage": {"value": storageText}}, "_links": {"base": "https://acme.example.org/wiki", "webui": "/spaces/HALL/pages/42/Lamps"}})


def pageText(storageText):
    return pageAnswerOf(storageText)[1]["text"]


openIssue = {"key": "RMM-7", "self": "https://acme.example.org/rest/api/3/issue/10007",
             "fields": {"summary": 'The "lamp" \\ of the hall', "status": {"name": "In Progress"}, "issuetype": {"name": "Bug"}, "assignee": {"displayName": "Ann Lee"}, "updated": "2026-12-20T10:00:00.000+0200",
                        "comment": {"comments": [{"id": "1", "author": {"displayName": "Bo"}, "created": "2026-12-19T09:00:00.000+0200"}]}},
             "renderedFields": {"description": '<p>It is <b>dark</b>, see <a href="/browse/RMM-1">RMM-1</a>.</p>', "comment": {"comments": [{"id": "1", "body": "<p>I look at it.</p>"}]}}}
check("a task of Jira with its state, whose it is, its text and what was said", readDocument("jira", "RMM-7", openIssue),
      (0, {"source": "jira", "id": "RMM-7", "name": 'The "lamp" \\ of the hall', "kind": "Bug", "state": "In Progress", "person": "Ann Lee", "version": "", "since": "2026-12-20T10:00:00.000+0200",
           "text": "It is **dark**, see [RMM-1](https://acme.example.org/browse/RMM-1).", "said": [{"member": "Bo", "since": "2026-12-19T09:00:00.000+0200", "text": "I look at it."}], "isCut": False, "isSaidCut": False}, ["/rest/api/3/issue/RMM-7"]))
check("a task with nobody, no text and nothing said", readDocument("jira", "RMM-8", {"key": "RMM-8", "fields": {"summary": "Bare", "status": None, "issuetype": None, "assignee": None, "updated": None}, "renderedFields": {"description": None}})[1],
      {"source": "jira", "id": "RMM-8", "name": "Bare", "kind": "", "state": "", "person": "", "version": "", "since": "", "text": "", "said": [], "isCut": False, "isSaidCut": False})
check("a page of Confluence with its version", pageAnswerOf("<h2>Hall &amp; stairs</h2><p>Two<br/>lines</p>"),
      (0, {"source": "confluence", "id": "42", "name": "Lamps", "kind": "", "state": "", "person": "", "version": "7", "since": "2026-12-21T10:00:00.000Z", "text": "## Hall & stairs\n\nTwo\nlines", "said": [], "isCut": False, "isSaidCut": False}, ["/wiki/api/v2/pages/42"]))
check("text that looks like Markdown stays text", pageText("<p># 1 * 2 * 3 [a](b) `c` a_b_c &lt;i&gt; | 4</p>"), "\\# 1 \\* 2 \\* 3 \\[a\\](b) \\`c\\` a\\_b\\_c \\<i\\> \\| 4")
check("an address in a text stays whole", pageText("<p>See https://acme.example.org/a_b-c?d=1 there</p>"), "See https://acme.example.org/a_b-c?d=1 there")
check("lists in lists, numbered and not", pageText("<ul><li><p>One</p><ol><li>First</li><li>Second</li></ol></li><li>Two</li></ul>"), "- One\n  1. First\n  2. Second\n- Two")
check("a table, its cells on one line, a short row filled by the reader", pageText("<table><tbody><tr><th><p>Lamp</p></th><th>Watt</th></tr><tr><td><p>Hall</p><p>left</p></td><td>4<br/>5</td></tr></tbody></table>"), "| Lamp | Watt |\n| --- | --- |\n| Hall left | 4 5 |")
check("a macro of code keeps its text as it is, with a sign of the end of a section in it",
      pageText('<ac:structured-macro ac:name="code"><ac:parameter ac:name="language">bash</ac:parameter><ac:plain-text-body><![CDATA[if [ "$a" > 1 ] ; then\n\techo "<b>&amp;"\nfi]]></ac:plain-text-body></ac:structured-macro>'), '```bash\nif [ "$a" > 1 ] ; then\n\techo "<b>&amp;"\nfi\n```')
check("code that holds a fence gets a longer one", pageText("<pre>a\n```\nb</pre>"), "````\na\n```\nb\n````")
check("a box of Confluence is a quote with its title", pageText('<ac:structured-macro ac:name="info"><ac:parameter ac:name="title">Mind</ac:parameter><ac:rich-text-body><p>Hot</p><p>lamp</p></ac:rich-text-body></ac:structured-macro>'), "> **Mind**\n>\n> Hot\n>\n> lamp")
check("a macro the Hub cannot draw is named, one with no content of its own is left out", pageText('<ac:structured-macro ac:name="toc"/><p>Text</p><ac:structured-macro ac:name="roadmap"/>'), "Text\n\n*(roadmap)*")
check("a state, a picture, a link to a page and tasks",
      pageText('<p>Is <ac:structured-macro ac:name="status"><ac:parameter ac:name="title">DONE</ac:parameter></ac:structured-macro> <ac:image><ri:attachment ri:filename="lamp 1.png"/></ac:image> <ac:link><ri:page ri:content-title="Bulbs"/></ac:link></p>'
               '<ac:task-list><ac:task><ac:task-id>1</ac:task-id><ac:task-status>complete</ac:task-status><ac:task-body>Buy</ac:task-body></ac:task><ac:task><ac:task-id>2</ac:task-id><ac:task-status>incomplete</ac:task-status><ac:task-body>Fit</ac:task-body></ac:task></ac:task-list>'),
      "Is **DONE** ![lamp 1.png](lamp%201.png) [Bulbs](https://acme.example.org/wiki/display/HALL/Bulbs)\n\n- ☑ Buy\n- ☐ Fit")
check("a link that runs something is text, one inside the site gets its host", pageText('<p><a href="javascript:alert(1)">Bad</a> <a href="/wiki/x">Good</a></p>'), "Bad [Good](https://acme.example.org/wiki/x)")
longPage = pageAnswerOf("<p>lamps</p>" * 60000)[1]
check("links to pages of the same space and of another, with words of their own, and a task named by its key",
      pageText('<p><ac:link><ri:page ri:content-title="Plan (new) &amp; old"/><ac:plain-text-link-body><![CDATA[the plan]]></ac:plain-text-link-body></ac:link> <ac:link><ri:page ri:space-key="ROOF" ri:content-title="Lamps"/></ac:link> <ac:link><ri:user ri:account-id="1"/></ac:link> '
               '<ac:structured-macro ac:name="jira"><ac:parameter ac:name="key">RMM-7</ac:parameter></ac:structured-macro></p>'),
      "[the plan](https://acme.example.org/wiki/display/HALL/Plan+%28new%29+%26+old) [Lamps](https://acme.example.org/wiki/display/ROOF/Lamps) *@…* [RMM-7](https://acme.example.org/browse/RMM-7)")
titleStatus, titleFrame, titleAddresses = askSite("outside-read", {"source": "confluence", "id": 'HALL/The "big" lamp'}, {**pageAnswer, "title": "Lamps", "body": {"storage": {"value": "<p>On</p>"}}}, 200, True, "")
check("a page named by its space and its title is found, then read under its own id", (titleStatus, titleFrame["arguments"]["id"], titleFrame["arguments"]["text"], titleAddresses[0].path, urllib.parse.parse_qs(titleAddresses[0].query)["cql"], titleAddresses[1].path),
      (0, "42", "On", "/wiki/rest/api/search", ['type = page AND space = "HALL" AND title = "The \\"big\\" lamp"'], "/wiki/api/v2/pages/42"))
check("a title no page has", readDocument("confluence", "HALL/Gone", {"results": []}), (1, "confluence has no HALL/Gone, or does not show it to this rig", ["/wiki/rest/api/search"]))
check("a space that is no word asks nobody", readDocument("confluence", 'HA" OR 1/Lamps'), (1, "no such page", []))
check("a name of a picture leaves as one word of an address", pageText('<p><ac:image><ri:attachment ri:filename="100% (new)/a&amp;b.png"/></ac:image></p>'), "![a&b.png](100%25%20%28new%29%2Fa%26b.png)")


def readPicture(sourceName, documentId, pictureName, pictureBytes, siteAnswer=None, siteStatus=200, isSet=True, roleName=""):
    with open(os.path.join(rigRoot, "picture"), "wb") as pictureFile:
        pictureFile.write(pictureBytes)
    runStatus, shownAnswer, askedAddresses = askSite("outside-picture", {"source": sourceName, "id": documentId, "name": pictureName}, siteAnswer, siteStatus, isSet, roleName)
    return runStatus, shownAnswer if runStatus else shownAnswer["arguments"], [askedAddress.path + ("?" + askedAddress.query if askedAddress.query else "") for askedAddress in askedAddresses]


pngBytes, foundFile = b"\x89PNG\r\n\x1a\n\x00\x00\n\n", {"results": [{"id": "att9", "title": "lamp 1.png"}]}
pageSteps = ["/wiki/api/v2/pages/42/attachments?filename=lamp%201.png&limit=1", "/wiki/rest/api/content/42/child/attachment/att9/download"]
check("a picture of a page is found by its name, and comes whole", readPicture("confluence", "42", "lamp%201.png", pngBytes, foundFile),
      (0, {"source": "confluence", "id": "42", "name": "lamp%201.png", "data": "data:image/png;base64," + base64.b64encode(pngBytes).decode()}, pageSteps))
for pictureKind, pictureBytes in (("jpeg", b"\xff\xd8\xff\xe0rest"), ("gif", b"GIF89arest"), ("webp", b"RIFF\x01\x02\x03\x04WEBPrest")):
    pictureStatus, pictureFrame, pictureAddresses = readPicture("jira", "RMM-7", "https://acme.example.org/rest/api/3/attachment/content/10001", pictureBytes)
    check("a picture of a task as %s" % pictureKind, (pictureStatus, pictureFrame["data"].partition(",")[0], pictureAddresses), (0, "data:image/%s;base64" % pictureKind, ["/rest/api/3/attachment/content/10001?redirect=false"]))
check("a small picture of a task is asked for as the whole one", readPicture("jira", "RMM-7", "/secure/thumbnail/10001/lamp.png", pngBytes)[2], ["/rest/api/3/attachment/content/10001?redirect=false"])
check("what is no picture stays there", readPicture("jira", "RMM-7", "/secure/attachment/10001/a.svg", b"<svg onload='x()'/>")[:2], (1, "this is no picture the Hub can show"))
check("a name no file of the page has", readPicture("confluence", "42", "gone.png", pngBytes, {"results": []}), (1, "confluence has no such picture, or does not show it to this rig", ["/wiki/api/v2/pages/42/attachments?filename=gone.png&limit=1"]))
for wrongSource, wrongId, wrongName in (("confluence", "42", "a.png&limit=9"), ("confluence", "42/x", "a.png"), ("jira", "RMM-7", "/rest/api/3/users"), ("jira", "RMM-7/x", "/secure/attachment/1/a.png"), ("elsewhere", "42", "a.png")):
    check("no other address of the site: %s %s %s" % (wrongSource, wrongId, wrongName), readPicture(wrongSource, wrongId, wrongName, pngBytes, foundFile)[::2], (1, []))
check("no picture in the role of one product", readPicture("confluence", "42", "lamp%201.png", pngBytes, foundFile, roleName="product:rmm2")[::2], (1, []))
check("a picture the account may not see", readPicture("jira", "RMM-7", "/secure/attachment/10001/a.png", pngBytes, siteStatus=403)[:2], (1, "jira has no such picture, or does not show it to this rig"))
check("a picture over the limit", readPicture("jira", "RMM-7", "/secure/attachment/10001/a.png", pngBytes + b"x" * 2097152)[:2], (1, "this picture is too large to be shown here"))
check("no picture is left in the rig", [leftName for leftName in os.listdir(os.path.join(os.environ["MMDAPP"], ".local/temp")) if "outside-picture" in leftName], [])
check("a very long page is cut between two paragraphs, and says so", (len(longPage["text"]) in range(262100, 262145), longPage["text"].endswith("\n\nlamps"), longPage["isCut"]), (True, True, True))
manySaid = [{"id": str(saidNumber), "author": {"displayName": "Bo"}, "created": "", "body": "<p>word %d</p>" % saidNumber} for saidNumber in range(60)]
for caseText, sentSaid, saidTotal, wantSaid in (("of many comments the last ones are shown, and it says so", manySaid, 60, (50, "word 10", "word 59", True)), ("comments the site kept back are said too", manySaid[:3], 9, (3, "word 0", "word 2", True)), ("all comments shown", manySaid[:3], 3, (3, "word 0", "word 2", False))):
    saidArguments = readDocument("jira", "RMM-7", {"fields": {"summary": "Long talk", "comment": {"comments": sentSaid, "total": saidTotal}}, "renderedFields": {"comment": {"comments": sentSaid}}})[1]
    check(caseText, (len(saidArguments["said"]), saidArguments["said"][0]["text"], saidArguments["said"][-1]["text"], saidArguments["isSaidCut"]), wantSaid)
check("an id that is none of the source asks nobody", [readDocument(*idCase)[1:] for idCase in (("jira", "RMM-7/../x"), ("jira", "42"), ("confluence", "RMM-7"), ("confluence", ""), ("elsewhere", "42"))],
      [("no such task", []), ("no such task", []), ("no such page", []), ("no such page", []), ("no such source", [])])
check("what is not there, or is not shown to the rig", [readDocument("jira", "RMM-7", {}, siteStatus)[:2] for siteStatus in (404, 403, 500)], [(1, "jira has no RMM-7, or does not show it to this rig"), (1, "jira has no RMM-7, or does not show it to this rig"), (1, "jira did not answer")])
check("a rig with no account there", readDocument("jira", "RMM-7", isSet=False), (1, "this rig has no account in jira", []))
check("in the role of one product nothing is read", readDocument("jira", "RMM-7", openIssue, roleName="product:rmm2"), (1, "jira is read for the whole rig, not for one product", []))
check("an answer that is no document", readDocument("jira", "RMM-7", ["odd"])[:2], (1, "jira did not answer"))

ownSite = "https://" + siteKeys["JIRA_SITE"]
check("the sites of the rig are named, and nothing is asked of them", askSite("outside-sites", {}, None, 200, True, ""), (0, {"command": "outside-sites", "arguments": {"jira": ownSite, "confluence": ownSite}}, []))
check("a rig with no account names none", askSite("outside-sites", {}, None, 200, False, ""), (0, {"command": "outside-sites", "arguments": {"jira": "", "confluence": ""}}, []))
check("in the role of the team all four answer as with no role chosen", (search("jira", "lamp", issueAnswer, roleName="team"), readDocument("jira", "RMM-7", openIssue, roleName="team"), readPicture("confluence", "42", "lamp%201.png", pngBytes, foundFile, roleName="team"), askSite("outside-sites", {}, None, 200, True, "team")),
      (search("jira", "lamp", issueAnswer), readDocument("jira", "RMM-7", openIssue), readPicture("confluence", "42", "lamp%201.png", pngBytes, foundFile), askSite("outside-sites", {}, None, 200, True, "")))
check("in the role of one product they are not named", askSite("outside-sites", {}, None, 200, True, "product:rmm2"), (1, "the sites are those of the whole rig, not of one product", []))

print("AgentsRigPortalOutsideCheck: %d passed, %d failed" % (caseCounts["PASS"], caseCounts["FAIL"]))
sys.exit(1 if caseCounts["FAIL"] else 0)
