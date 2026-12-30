##
## AgentsManagerScreen.Requests.py -- the folder Requests of Pending Questions: who asks for access, for a feature, or for an act on a person that the admins decide together, and what the person at this console does with each.
## It stands there, with its number, while the Hub of this host has one for that person. Its reads and acts are `--manager-request-*`.
## A part of the manager screen (LocalManagerScreen.py of `myx.distro-.local`): that file executes it, in its own namespace and in the order of its PARTS, and it is never run by itself.
##

import json

## Where a decision of the admins stands, in the words of the Hub.
REQUEST_STATES = {"open": "It waits for the other admins and owners. Nothing is changed yet.", "stuck": "The admins are divided, so an owner decides.", "agreed": "It was agreed and is done.",
                  "refused": "It was refused. Nothing is changed.", "failed": "It could not be done, for the reason given here."}
FOLDER_WORDS["requests"] = "who asks for access, for a feature, or for a change of a person, and your answer"

CALLS["request-agree"] = ["--manager-request-answer", "{id}", "yes"]
CALLS["request-refuse"] = ["--manager-request-answer", "{id}", "no"]
CALLS["request-drop"] = ["--manager-request-drop", "{id}"]
for requestAct, requestTitle, requestButton in (("request-agree", "Agree with it", "Agree"), ("request-refuse", "Refuse it", "Refuse"), ("request-drop", "Take the request off", "Take off")):
    DIALOGS[requestAct] = {"title": requestTitle, "feeds": requestAct.replace("-", ""), "controls": ({"name": "about", "kind": "text"},), "buttons": (("ok", requestButton), ("cancel", "Cancel"))}


def requestIsOpen(requestHeld):
    return requestHeld["kind"] == "person-request" and requestHeld["state"] in ("open", "stuck")


## What is asked for, in the words of the Hub.
def requestWants(requestHeld):
    actValues = requestHeld["arguments"]
    return {"access": "Asks for access", "feature-request": "Asks for the feature " + requestHeld["note"], "person-drop": "Asks to remove the access of this person",
            "person-suspend": "Asks to let this person in again" if actValues.get("act") == "admit" else "Asks to suspend this person",
            "person-keyword": "Asks to change what this role brings" if actValues.get("id", "").startswith("role:") else "Asks to change what this person may use",
            }.get(requestHeld["action"] or requestHeld["kind"], "Asks to save the details or the tier of this person")


## What `--manager-request-list` printed, a row a request, the longest waiting first: the service moves one that is answered to its end. Each field is the inside of a JSON string.
def requestLevels(readKey, requestLevel, requestText):
    requestRows = []
    for requestLine in requestText.splitlines():
        requestFields = requestLine.split("\t")
        if requestFields[0] == "row" and len(requestFields) >= 12:
            requestHeld = dict(zip(("id", "kind", "name", "note", "text", "since", "action", "state", "answer", "mine", "arguments"), (json.loads('"%s"' % requestField) for requestField in requestFields[1:])))
            requestRow = newRow(requestHeld["id"], requestHeld["name"], "request", False, list(requestHeld.values()))
            requestHeld["arguments"] = json.loads(requestHeld["arguments"])
            requestRow["request"] = requestHeld
            requestRow["tail"] = requestHeld["state"] or {"access": "access", "feature-request": "feature"}[requestHeld["kind"]]
            requestRows.append(requestRow)
    return {requestLevel: sorted(requestRows, key=lambda requestRow: requestRow["request"]["since"])}


ROW_FORMS["requests"] = {"parse": requestLevels}


## The left window of a request: what is asked, by whom, the values of the act, the words, and what is done with it here.
def requestFocus(state, row):
    if not row.get("request"):
        return None
    requestHeld = row["request"]
    isAct = requestHeld["kind"] == "person-request"
    focusLines = [looked(cellLine, BOLD) for cellLine in wrapToCells("%s: %s" % (requestWants(requestHeld), requestHeld["name"]), max(10, state.viewWidth - 1))]
    if isAct:
        focusLines += wrapToCells(REQUEST_STATES.get(requestHeld["state"], requestHeld["state"]), max(10, state.viewWidth - 1))
    focusLines += factLines([(factName, factValue) for factName, factValue in (
        ("asked by", "you" if requestHeld["mine"] else requestHeld["note"] if isAct else requestHeld["name"]),
        ("signed in with", requestHeld["note"] if requestHeld["kind"] == "access" else ""),
        ("asked", requestHeld["since"]),
        ("your answer", {"yes": "you agreed", "no": "you refused"}.get(requestHeld["answer"], ""))) if factValue], state.viewWidth)
    actFacts = [(valueName, str(valueText).replace("\n", ", ")) for valueName, valueText in requestHeld["arguments"].items() if valueText != ""]
    if actFacts:
        focusLines += headingLines("What it is about") + factLines(actFacts, state.viewWidth)
    if requestHeld["text"]:
        focusLines += headingLines("The reason" if isAct else "The words") + [cellLine for textLine in requestHeld["text"].splitlines() for cellLine in (wrapToCells(textLine, max(10, state.viewWidth - 1)) or [""])]
    return focusLines + [""] + wrapToCells({"access": "To let this person in, add the address to a contact under Contacts. The request is gone then.",
                                            "feature-request": "To give it, give the contact that keyword under Contacts: k on the contact. The request is gone then."}.get(requestHeld["kind"], "The admins decide on this together. It is done once more than half of the admins and owners agree, or as soon as one owner does."), max(10, state.viewWidth - 1))


## The table of the folder, or that nothing waits.
def requestSummary(state, path, row, form):
    requestRows = listedRows(state, path)
    if requestRows is None:
        return None
    if not requestRows:
        return [looked("No request waits.", BOLD)]
    return tableSummaryLines(state, ("ASKED", "WHO OR WHAT", "ASKS FOR", "STATE"), [[held["request"]["since"], held["label"], requestWants(held["request"]), held["request"]["state"]] for held in requestRows], ("key", "text", "text", "enum"))


## How many there are, None before that is known; and whether the folder stands in Pending Questions.
def requestsWaiting(state):
    return int(state.counters["requests"]) if "requests" in state.counters else None


def requestsWaitHere(state, path):
    return bool(requestsWaiting(state))


def requestNeeds(state):
    return None if requestsWaiting(state) is None else [{"id": "requests", "label": "Requests", "count": requestsWaiting(state), "place": "@pending/requests"}]


## Why that answer is not given, or nothing where it can be.
def requestAnswerRefusal(state, row, answerWord):
    if row is None or not row.get("request"):
        return "that is no request"
    requestHeld = row["request"]
    if requestHeld["kind"] != "person-request":
        return "it is given under Contacts, or dismissed here"
    if not requestIsOpen(requestHeld):
        return "it is decided"
    return "that is your answer already" if requestHeld["answer"] == answerWord else ""


def requestDropRefusal(state, row):
    if row is None or not row.get("request"):
        return "that is no request"
    return "only who asked takes it back: refuse it" if row["request"]["kind"] == "person-request" and not row["request"]["mine"] else ""


## Asks before each act, with what it does.
def askRequestAct(state, row, actName):
    requestHeld = row["request"]
    if actName == "request-drop":
        aboutLines = ["Dismiss this request? The address cannot ask again for 30 days."] if requestHeld["kind"] == "access" else ["Dismiss this request? The person sees that, and cannot ask again for 30 days."] if requestHeld["kind"] == "feature-request" \
            else ["Take this request back? Nothing is changed."] if requestIsOpen(requestHeld) else ["It is decided. This takes it off your list."]
    else:
        aboutLines = ["The admins decide on this together. It is done once more than half of the admins and owners agree, or as soon as one owner does."]
    openDialog(state, actName, {"about": {"lines": [requestWants(requestHeld) + "."] + aboutLines}}, {"id": row["id"], "viewKey": viewKeyOf(state)}, "%s: %s" % (DIALOGS[actName]["title"], requestHeld["name"]))
    return ""


def submitRequestAct(state, dialog, button):
    askCall(state, dialog["name"], dialog["about"]["id"], callWords(dialog["name"], dialog["about"]["id"]), None, {"viewKey": dialog["about"]["viewKey"]})
    return None


## An answer that decides nothing yet says for what it waits. One that was refused printed nothing, and the screen shows its reason.
def requestAnswered(text, about, width):
    answerFields = text.strip().split("\t")
    answerSaid = REQUEST_STATES.get("agreed" if answerFields[0] == "done" else answerFields[-1], "")
    return ("the answer", wrapToCells(answerSaid, max(10, width - 1)), answerSaid)


ACTION_HANDLERS["request-agree"] = lambda state, row: askRequestAct(state, row, "request-agree")
ACTION_HANDLERS["request-refuse"] = lambda state, row: askRequestAct(state, row, "request-refuse")
ACTION_HANDLERS["request-drop"] = lambda state, row: askRequestAct(state, row, "request-drop")
ACTION_FITS["request-agree"] = lambda state, row: not requestAnswerRefusal(state, row, "yes")
ACTION_FITS["request-refuse"] = lambda state, row: not requestAnswerRefusal(state, row, "no")
ACTION_FITS["request-drop"] = lambda state, row: not requestDropRefusal(state, row)
ACTION_REFUSALS["request-agree"] = lambda state, row: requestAnswerRefusal(state, row, "yes")
ACTION_REFUSALS["request-refuse"] = lambda state, row: requestAnswerRefusal(state, row, "no")
ACTION_REFUSALS["request-drop"] = requestDropRefusal
DIALOG_HANDLERS["request-agree"] = DIALOG_HANDLERS["request-refuse"] = DIALOG_HANDLERS["request-drop"] = submitRequestAct
ACTION_ANSWERS["request-agree"] = ACTION_ANSWERS["request-refuse"] = requestAnswered
ACTION_ANSWERS["request-drop"] = lambda text, about, width: ("taking the request off", [], "the request is off the list")


## ---- the plugin: `Requests` ----

registerPlugin({
    "name": "requests",
    "apps": ("agents",),
    "rows": {"@pending": (("requests", "Requests", "requests-folder", True, "requestsWaitHere"),)},
    "counted": {"@pending/requests": "requestsWaiting"},
    "integrates": {"dashboard": {"needs": ({"ids": ("requests",), "from": "requestNeeds"},)}},
    "summaries": {"@pending/requests": {"lines": "requestSummary"}},
    "focus": {"@pending/requests": "requestFocus"},
    "reads": {"list:@pending/requests": {"operation": ["--manager-request-list"], "rows": "requests", "count": "requests"}},
    "commands": (
        {"name": "requestagree", "keys": ("ENTER", "y"), "menu": ("view", 3), "label": "~A~gree with the request...", "status": "Agree", "window": "list", "views": ("@pending/requests",),
         "for": "a request", "on": ("@pending/requests:request",), "only": True, "says": "agree", "does": ("action", "request-agree"), "calls": ("request-agree",)},
        {"name": "requestrefuse", "keys": ("j",), "menu": ("view", 3), "label": "Re~f~use the request...", "status": "Refuse", "window": "list", "views": ("@pending/requests",),
         "for": "a request", "on": ("@pending/requests:request",), "does": ("action", "request-refuse"), "calls": ("request-refuse",)},
        {"name": "requestdrop", "keys": ("d",), "menu": ("view", 3), "label": "~T~ake the request off...", "status": "Take off", "window": "list", "views": ("@pending/requests",),
         "for": "a request", "on": ("@pending/requests:request",), "does": ("action", "request-drop"), "calls": ("request-drop",)},
    ),
})
