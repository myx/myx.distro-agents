#!/usr/bin/env python3
## AgentsRigPortalSessionCheck.py <package> <scratch folder> -- the cases of AgentsRigPortalSessionCheck.test.sh, which makes the scratch rig. One line a case, and exit 1 with any failed.

import glob
import json
import os
import subprocess
import sys

packageRoot, rigTmp = sys.argv[1:3]
sessionsRoot = os.path.join(rigTmp, "ws/.local/agents/sessions")
caseCounts = {"PASS": 0, "FAIL": 0}


def check(caseText, gotValue, wantValue):
    caseWord = "PASS" if gotValue == wantValue else "FAIL"
    caseCounts[caseWord] += 1
    print("  %s  %s" % (caseWord, caseText) + ("" if caseWord == "PASS" else "\n        got:  %r\n        want: %r" % (gotValue, wantValue)), flush=True)


def act(actionName, sessionId, **moreArguments):
    ## the exit status, and the frame or the reason of a refusal
    runResult = subprocess.run(["bash", os.path.join(packageRoot, "sh-lib/rig/AgentsRigPortalTool.sh"), "execute-action"],
                               input=json.dumps({"person": {"account": "ada", "tier": "tier-owner"}, "role": "", "arguments": dict(moreArguments, action=actionName, device=sessionId)}), capture_output=True, text=True)
    return runResult.returncode, runResult.stdout if runResult.returncode == 0 else (runResult.stderr.strip().splitlines() or [""])[-1]


def markOf(folderName, markName):
    ## the last word of a mark names who set it
    try:
        with open(os.path.join(sessionsRoot, folderName, markName), encoding="utf-8") as markFile:
            return markFile.read().split()[-1]
    except FileNotFoundError:
        return None


def chatOf(sessionId):
    chatText = ""
    for chatName in glob.glob(os.path.join(sessionsRoot, sessionId, "**"), recursive=True):
        if os.path.isfile(chatName) and not chatName.endswith(".index"):
            with open(chatName, encoding="utf-8") as chatFile:
                chatText += chatFile.read()
    return chatText


check("a pause holds the session under the name of the person", (act("pause", "s-one"), markOf("s-one", "paused")), ((0, ""), "user-portal-ada"))
check("the members read who paused it", "user-portal-ada -> all:\nThis session is paused." in chatOf("s-one"), True)
check("a resume ends the pause", (act("resume", "s-one"), markOf("s-one", "paused")), ((0, ""), None))
check("a message is left whole, from the person", (act("message", "s-one", text='Light the "hall" $(id)\nand the office'), 'user-portal-ada -> all:\nLight the "hall" $(id)\nand the office\n' in chatOf("s-one")), ((0, ""), True))
check("an empty message is refused", act("message", "s-one", text=" \n "), (1, "the message is empty"))
check("a message nobody can be left is refused in words of the portal", act("message", "s-none", text="Hello"), (1, "the message could not be left in this session"))
consoleResult = subprocess.run(["bash", os.path.join(packageRoot, "sh-scripts/DistroAgentsTools.fn.sh"), "--manager-session-pause", "--session-id", "s-one"], env=dict(os.environ, managerPortalAccount="boss"), capture_output=True, text=True)
check("a console call cannot take the name of a person of the portal", (consoleResult.returncode, (markOf("s-one", "paused") or "").startswith("user-"), markOf("s-one", "paused") == "user-portal-boss"), (0, True, False))
act("resume", "s-one")
check("a stop dismisses the run under the name of the person", (act("stop", "s-one"), markOf("box1", "dismissed")), ((0, ""), "user-portal-ada"))
check("a session with nothing going on is not stopped", (act("stop", "s-two"), markOf("box2", "dismissed")), ((1, "nothing goes on in this session"), None))
check("a session no one has", (act("pause", "../s-one"), act("stop", "")), ((1, "no such session"), (1, "no such session")))
check("a session whose run no work item names cannot be started again", act("restart", "s-three"), (1, "no work item names this run, so it cannot be started again"))
check("nor can another run of it", act("restart", "s-three", run="box3"), (1, "no work item names this run, so it cannot be started again"))
check("a session that runs is stopped first", act("restart", "s-four"), (1, "the session still runs: stop it first"))
check("a run of another session is not started by way of this one", (act("restart", "s-three", run="box2"), act("restart", "s-three", run="s-four")), ((1, "no such run in this session"),) * 2)
check("a run no one has", (act("restart", "s-three", run="box9"), act("restart", "s-three", run="../box3")), ((1, "no such run in this session"),) * 2)
check("a session no one has is not started again", act("restart", "s-none"), (1, "no such session"))
check("a restart asks for a session", act("restart", ""), (1, "no such session"))
check("an action that is not built is refused", act("rename", "s-one"), (1, "this rig does not take that action yet"))

print("AgentsRigPortalSessionCheck: %d passed, %d failed" % (caseCounts["PASS"], caseCounts["FAIL"]))
sys.exit(1 if caseCounts["FAIL"] else 0)
