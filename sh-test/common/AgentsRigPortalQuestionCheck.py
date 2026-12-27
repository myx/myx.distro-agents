#!/usr/bin/env python3
## AgentsRigPortalQuestionCheck.py <package> <scratch folder> -- the cases of AgentsRigPortalQuestionCheck.test.sh, which makes the scratch rig. One line a case, and exit 1 with any failed.

import glob
import json
import os
import subprocess
import sys

packageRoot, rigTmp = sys.argv[1:3]
caseCounts = {"PASS": 0, "FAIL": 0}


def check(caseText, gotValue, wantValue):
    caseWord = "PASS" if gotValue == wantValue else "FAIL"
    caseCounts[caseWord] += 1
    print("  %s  %s" % (caseWord, caseText) + ("" if caseWord == "PASS" else "\n        got:  %r\n        want: %r" % (gotValue, wantValue)), flush=True)


def askId(fileName):
    with open(os.path.join(rigTmp, fileName), encoding="utf-8") as idFile:
        return idFile.read().strip()


def askTool(commandName, accountName, commandArguments, roleName="", moreEnviron=None):
    ## the arguments of the frame, or the exit status and the reason of a refusal
    runResult = subprocess.run(["bash", os.path.join(packageRoot, "sh-lib/rig/AgentsRigPortalTool.sh"), commandName], env=dict(os.environ, **(moreEnviron or {})),
                               input=json.dumps({"person": {"account": accountName, "tier": "tier-owner"}, "role": roleName, "arguments": commandArguments}), capture_output=True, text=True)
    if runResult.returncode != 0:
        return runResult.returncode, (runResult.stderr.strip().splitlines() or [""])[-1]
    return json.loads(runResult.stdout)["arguments"]


def readQuestion(accountName, fileName):
    return askTool("question-read", accountName, {"question": askId(fileName)})


def answerQuestion(accountName, fileName, answerText, commentText="", roleName="", moreEnviron=None):
    return askTool("question-answer", accountName, {"question": askId(fileName), "answer": answerText, "comment": commentText}, roleName, moreEnviron)


def recordOf(fileName, *fieldNames):
    ## the owner of the store reads it, open or closed
    readText = subprocess.run(["bash", "-c", '. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/questions/AgentsTools.PendingPaths.decl.include" ; . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/questions/AgentsTools.Escalation.decl.include" ; '
                               'AgentsToolsPendingPathsRecordPathInto recordPath "$1" || exit 1 ; shift ; for fieldName in "$@" ; do AgentsToolsEscalation "$recordPath" "$fieldName" ; echo ; done', "record", askId(fileName), *fieldNames],
                              capture_output=True, text=True, check=True).stdout
    return readText.splitlines()


def wordsOf(questionData):
    return questionData["form"], [answerData["word"] for answerData in questionData["answers"]]


check("a plain question takes words", wordsOf(readQuestion("ada", "ask-words")), ("words", []))
check("a question to someone else does not exist", (readQuestion("ada", "ask-one"), answerQuestion("ada", "ask-one", "keep")), ((1, "no such question"), (1, "no such question")))
check("nor does one to a member of the team", readQuestion("boss", "ask-member"), (1, "no such question"))
check("a question no one asked", askTool("question-read", "boss", {"question": "../ask"}), (1, "no such question"))
check("a decision gives its options, with their texts", (readQuestion("boss", "ask-one")["form"], readQuestion("boss", "ask-one")["answers"]),
      ("one", [{"value": "1", "word": "keep", "label": 'keep the "old" file'}, {"value": "2", "word": "drop", "label": "drop it"}]))
check("a question that takes several says so", wordsOf(readQuestion("boss", "ask-many")), ("many", ["keep", "drop"]))
check("a readback gives its words", wordsOf(readQuestion("boss", "ask-readback")), ("one", ["yes", "no", "correct"]))
check("a review gives its words to the owner", wordsOf(readQuestion("boss", "ask-review")), ("one", ["accept", "return", "reject"]))
check("another of the owner tier sees that it is not theirs", (readQuestion("vice", "ask-one"), answerQuestion("vice", "ask-one", "keep")), ((1, "this question was put to the owner of the rig"), (1, "this question was put to the owner of the rig")))
check("one of the owner tier who is suspended sees no question", (readQuestion("sid", "ask-one"), answerQuestion("sid", "ask-one", "keep")), ((1, "no such question"), (1, "no such question")))
check("the mark of the owner without the tier is nothing", answerQuestion("fake", "ask-one", "keep"), (1, "no such question"))
check("a contact grants no permission", (readQuestion("ada", "ask-foreign"), answerQuestion("ada", "ask-foreign", "allow-once")), ((1, "only the owner of the rig gives this answer"), (1, "only the owner of the rig gives this answer")))

check("a word the question has not", answerQuestion("boss", "ask-one", "maybe"), (1, "that is no answer of this question"))
check("no answer at all", answerQuestion("boss", "ask-one", ""), (1, "no answer is given"))
check("nothing of that touched the question", recordOf("ask-one", "status"), ["reply-pending"])
check("a member of the team cannot answer through the portal", (answerQuestion("boss", "ask-one", "1", moreEnviron={"MDAT_SPAWN_AGENT": "keeper-x"})[0] in (1, 2), recordOf("ask-one", "status")), (True, ["reply-pending"]))
check("the owner answers by the number", answerQuestion("boss", "ask-one", "1", "as before", "product:rmm2"), {"question": askId("ask-one")})
check("the answer is the word of the owner, and the record names contact, role and portal", recordOf("ask-one", "status", "verdict", "verdict-text", "answered-by", "answered-session"),
      ["reply-received", "keep", "as before", "human-owner", "portal:boss/product:rmm2"])
check("a second answer is refused", answerQuestion("boss", "ask-one", "2"), (1, "the question is answered already"))
check("and a second read says the same", readQuestion("boss", "ask-one"), (1, "the question is answered already"))
answerQuestion("boss", "ask-many", "1 2", "both")
check("several options are one answer", recordOf("ask-many", "verdict", "verdict-text"), ["keep drop", "both"])
reviewAnswer = answerQuestion("boss", "ask-review", "accept")
check("a verdict the rig does not take is refused with its reason, and none is recorded", (reviewAnswer[0], "was not applied" in reviewAnswer[1], recordOf("ask-review", "verdict")), (1, False, [""]))


def boardItem(verdictWord):
    ## the state that holds the item, and its text
    itemPaths = glob.glob(os.path.join(rigTmp, "data/board/*/task-20261120T0800Z-%s.md" % verdictWord))
    return [(os.path.basename(os.path.dirname(itemPath)), open(itemPath, encoding="utf-8").read()) for itemPath in itemPaths]


check("another of the owner tier gives no verdict on finished work", (answerQuestion("vice", "ask-accept", "accept"), [stateName for stateName, _ in boardItem("accept")]), ((1, "this question was put to the owner of the rig"), ["review"]))
for verdictWord, commentText, wantState, wantRecord in (("accept", "", "processed", "verdict: accepted"), ("return", "Mend the last line", "running", "verdict: returned: Mend the last line"), ("reject", "Not wanted", None, "verdict: rejected: Not wanted")):
    givenAnswer = answerQuestion("boss", "ask-" + verdictWord, verdictWord, commentText)
    foundItems = boardItem(verdictWord)
    check("finished work: the owner may %s it" % verdictWord, (givenAnswer, len(foundItems), wantRecord in foundItems[0][1], wantState in (None, foundItems[0][0]), foundItems[0][0] != "review"), ({"question": askId("ask-" + verdictWord)}, 1, True, True, True))
    check("and the question of it is closed", recordOf("ask-" + verdictWord, "status", "verdict", "answered-session"), ["reply-received", verdictWord, "portal:boss"])
answerQuestion("ada", "ask-words", "The second one, and\nnot $( the ) 'first'")
check("words stand as they were written, under the name of the contact", recordOf("ask-words", "answered-by", "answered-session") + ["The second one, and" in " ".join(recordOf("ask-words", "verdict", "verdict-text"))], ["ada", "portal:ada", True])
check("a request for the authority over a run is left to the console", (readQuestion("boss", "ask-authority"), answerQuestion("boss", "ask-authority", "deny"), recordOf("ask-authority", "status")),
      ((1, "this request is answered in the console"), (1, "this request is answered in the console"), ["reply-pending"]))

print("AgentsRigPortalQuestionCheck: %d passed, %d failed" % (caseCounts["PASS"], caseCounts["FAIL"]))
sys.exit(1 if caseCounts["FAIL"] else 0)
