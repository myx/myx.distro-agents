#!/usr/bin/env python3
## AgentsRigPortalQuestionWordsCheck.py -- the cases of AgentsRigPortalQuestionWordsCheck.test.sh, which makes the scratch origin. One line a case, and exit 1 with any failed.

import json
import os
import subprocess
import sys

rigRoot = os.environ["RIG_ROOT"]
caseCounts = {"PASS": 0, "FAIL": 0}
modelRows = "local-ai: installed\npart.stt-a.part: stt\npart.stt-a.state: installed\npart.stt-a.memory_bytes: 50\npart.chat-big.part: chat\npart.chat-big.state: installed\npart.chat-big.memory_bytes: 900\npart.chat-small.part: chat\npart.chat-small.state: installed\npart.chat-small.memory_bytes: 200\npart.chat-least.part: chat\npart.chat-least.state: not installed\npart.chat-least.memory_bytes: 100\n"


def check(caseText, gotValue, wantValue):
    caseWord = "PASS" if gotValue == wantValue else "FAIL"
    caseCounts[caseWord] += 1
    print("  %s  %s" % (caseWord, caseText) + ("" if caseWord == "PASS" else "\n        got:  %r\n        want: %r" % (gotValue, wantValue)), flush=True)


def ask(queryText, replyText="", partRows=modelRows):
    ## the words, or the reason of a refusal, then the model asked, then what it was asked
    for fileName, fileText in (("parts", partRows), ("reply", replyText if replyText.startswith("{") else json.dumps({"choices": [{"message": {"content": replyText}}]})), ("model", ""), ("prompt", "")):
        with open(os.path.join(rigRoot, fileName), "w", encoding="utf-8") as rigFile:
            rigFile.write(fileText)
    runResult = subprocess.run(["bash", os.path.join(os.environ["MDLT_ORIGIN"], "myx/myx.distro-agents/sh-lib/rig/AgentsRigPortalTool.sh"), "question-words"],
                               input=json.dumps({"person": {"account": "ada", "tier": "tier-client"}, "role": "", "arguments": {"query": queryText}}), capture_output=True, text=True)
    with open(os.path.join(rigRoot, "model"), encoding="utf-8") as modelFile, open(os.path.join(rigRoot, "prompt"), encoding="utf-8") as promptFile:
        askedModel, askedPrompt = modelFile.read().strip(), promptFile.read()
    if runResult.returncode:
        return (runResult.stderr.strip().splitlines() or [""])[-1], askedModel, askedPrompt
    answerFrame = json.loads(runResult.stdout)
    check("the frame for %r" % queryText, (answerFrame["command"], answerFrame["arguments"]["query"]), ("question-worded", queryText))
    return answerFrame["arguments"]["words"], askedModel, askedPrompt


askedWords, askedModel, askedPrompt = ask("Who mends the lamps?", "lamp, repair\nMaintenance")
check("the words of the model, in lower case", askedWords, ["lamp", "repair", "maintenance"])
check("the smallest installed chat model is asked", askedModel, "chat-small")
check("the question stands in the prompt", "Who mends the lamps?" in askedPrompt, True)
check("signs, numbering and repeats go, and so do common words", ask("Who mends the lamps?", '1. "Lamp"\n2. the lamp\n3. project = SECRET\n- a')[0], ["lamp", "project", "secret"])
check("words of another script are kept", ask("Кто чинит лампы?", "лампа ремонт")[0], ["лампа", "ремонт"])
check("a German question is one without its mark, and its common words go", ask("warum steht die Queue", "Warum steht die Queue in der Nacht")[0], ["steht", "queue", "nacht"])
check("an Italian one too, with a word cut before a vowel", ask("dov'è la coda", "Perché l’ordine è nella coda di notte")[0], ["ordine", "coda", "notte"])
check("a word that is common in another language alone is kept", ask("Why did the process die?", "process die su ai")[0], ["process", "die", "su", "ai"])
check("an English word is no sign of the language that shares it", ask("How did the quest end?", "How did the quest come to ai")[0], ["quest", "ai"])
check("a common word with another letter first goes in both its cases", ask("Über wen spricht er?", "Über wen spricht der Bericht")[0], ["spricht", "bericht"])
check("a compound name gives its words", ask("Who runs muwsd?", "rig-portal muwsd")[0], ["rig", "portal", "muwsd"])
check("thinking is no answer", ask("Who mends the lamps?", "<think>the user wants chairs</think>lamp")[0], ["lamp"])
check("no more than eight words are taken", len(ask("Who mends the lamps?", " ".join("word%d" % wordIndex for wordIndex in range(20)))[0]), 8)
check("a sentence for an answer is not taken", ask("Who mends the lamps?", "word " * 60)[0], ["word"])
check("a text that is no question asks no model", ask("lamp hall", "chair")[:2], ([], ""))
check("a rig with no model answers no words", ask("Who mends the lamps?", "chair", "local-ai: not installed\n")[:2], ([], ""))
check("a model that fails answers no words", ask("Who mends the lamps?", "{}")[0], [])
check("a question is one line", ask("Who?\nWhat?")[0], "the search is one line")

print("AgentsRigPortalQuestionWordsCheck: %d passed, %d failed" % (caseCounts["PASS"], caseCounts["FAIL"]))
sys.exit(1 if caseCounts["FAIL"] else 0)
