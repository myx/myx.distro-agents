##
## AgentsManagerScreen.Asked.py -- the folder What I Asked of Activity: what the person at this console asked the team, here or in the rig portal, what came of it, what they asked for in the Hub that admins decide, and a new question; and on the Board of Team Data the asks for planned work.
## A part of the manager screen (LocalManagerScreen.py of `myx.distro-.local`): that file executes it, in its own namespace and in the
## order of its PARTS, and it is never run by itself.
##

import json

## Each kind and each state of an ask, in the words of the rig portal.
ASKED_KINDS = {"question": "Question", "give": "Work asked for", "order": "Another order of work", "withdraw": "Work to take back", "feature": "New feature", "person": "Change of a person or a role"}
ASKED_STATES = {"open": "Waiting to be taken up", "taken": "Taken up, no answer yet", "answered": "Answered"}
## What came of what the admins decide, by the kind and the outcome.
ASKED_OUTCOMES = {"feature": {"waiting": "An admin decides", "dismissed": "Dismissed", "given": "It was given to you"},
                  "person": {"open": "The other admins and owners decide", "stuck": "The admins are divided, an owner decides", "agreed": "Agreed and done", "refused": "Refused, nothing is changed", "failed": "It could not be done"}}
FOLDER_WORDS["asked"] = "what you asked the team in the Hub, where it stands, and the answers"


## An answer is new until this person says it was read, here or in the rig portal.
def askedUnread(askedHeld):
    return askedHeld["state"] == "answered" and askedHeld["seen"] != "yes"


def askedWhere(askedHeld):
    if askedHeld.get("outcome"):
        return ASKED_OUTCOMES[askedHeld["kind"]].get(askedHeld["outcome"], askedHeld["outcome"])
    return "Answered, not read" if askedUnread(askedHeld) else ASKED_STATES.get(askedHeld["state"], askedHeld["state"])


## What `--manager-asked-list` printed, a row an ask, or the one row that says that nobody is named for the account. The newest stands first. Each field of an ask is the inside of a JSON string.
def askedLevels(readKey, askedLevel, askedText):
    askedRows = []
    for askedLine in askedText.splitlines():
        askedFields = askedLine.split("\t")
        if askedFields[0] == "nobody" and len(askedFields) >= 2:
            askedRows.append(newRow(askedFields[1], "Nobody is named here", "nobody", False, askedFields))
        elif askedFields[0] == "row" and len(askedFields) >= 11:
            askedHeld = dict(zip(("id", "kind", "title", "text", "asked", "state", "answer", "answered", "by", "seen", "outcome", "action", "act"), (json.loads('"%s"' % askedField) for askedField in askedFields[1:])))
            askedRow = newRow(askedHeld["id"], askedHeld["title"], "asked", False, list(askedHeld.values()))
            askedRow["asked"] = askedHeld
            askedRow["tail"] = "not read" if askedUnread(askedHeld) else askedHeld.get("outcome") or askedHeld["state"]
            if askedHeld["kind"] == "person":
                ## a request of the folder Requests, so that its words and its act serve here too
                askedRow["request"] = {"kind": "person-request", "name": askedHeld["title"], "note": "", "mine": "yes", "state": askedHeld["outcome"], "action": askedHeld["action"], "arguments": {"id": askedHeld["title"], "act": askedHeld["act"]}}
            askedRows.append(askedRow)
    return {askedLevel: sorted(askedRows, key=lambda askedRow: askedRow["asked"]["asked"] if "asked" in askedRow else "", reverse=True)}


ROW_FORMS["asked"] = {"parse": askedLevels}


## That nobody is named for the account at this console, and where an owner names one.
def askedNobody(state, accountName):
    return wrapToCells("No contact is named for the account %s, or more than one is, so what you asked cannot be found. An owner names one under Contacts: k on the contact gives it the keyword login:%s." % (accountName, accountName), max(10, state.viewWidth - 1))


## The left window for the ask selected: its facts, then the words and the answer whole.
def askedFocus(state, row):
    if row["kind"] == "nobody":
        return askedNobody(state, row["id"])
    if not row.get("asked"):
        return None
    askedHeld = row["asked"]
    askedLines = factLines([(factName, factValue) for factName, factValue in (
        ("kind", requestWants(row["request"]) if "request" in row else ASKED_KINDS.get(askedHeld["kind"], askedHeld["kind"])),
        ("where it stands", askedWhere(askedHeld)),
        ("asked", askedHeld["asked"]),
        ("answered on", askedHeld["answered"]),
        ("answered by", askedHeld["by"]))], state.viewWidth)
    for partTitle, partText in (("Your words", askedHeld["text"]), ("The reason" if "request" in row else "The answer", askedHeld["answer"])):
        if partText:
            askedLines += headingLines(partTitle) + [cellLine for textLine in partText.splitlines() for cellLine in (wrapToCells(textLine, max(10, state.viewWidth - 1)) or [""])]
    return askedLines


## The table of the folder, or that nothing was asked.
def askedSummary(state, path, row, form):
    askedRows = listedRows(state, path)
    if askedRows is None:
        return None
    if not askedRows:
        return [looked("You have not asked anything yet.", BOLD)]
    if askedRows[0]["kind"] == "nobody":
        return askedNobody(state, askedRows[0]["id"])
    return tableSummaryLines(state, ("ASKED", "WHAT", "KIND", "WHERE IT STANDS"),
                             [[held["asked"]["asked"], held["label"], ASKED_KINDS.get(held["asked"]["kind"], held["asked"]["kind"]), askedWhere(held["asked"])]
                              for held in askedRows], ("key", "text", "enum", "enum"))


## `v` on a new answer: it was read.
def askedSeen(state, row):
    askCall(state, "asked-seen", row["id"], callWords("asked-seen", row["id"]), None)
    return "marked as read: %s" % row["label"]


## `d` on a request about a person: the act of the folder Requests.
ACTION_HANDLERS["asked-off"] = lambda state, row: askRequestAct(state, row, "request-drop")
ACTION_FITS["asked-off"] = lambda state, row: bool(row and row.get("request"))
ACTION_REFUSALS["asked-off"] = lambda state, row: "only a request about a person is taken off"

CALLS["asked-seen"] = ["--manager-asked-seen", "{id}"]
ACTION_HANDLERS["asked-seen"] = askedSeen
ACTION_FITS["asked-seen"] = lambda state, row: bool(row and row.get("asked") and askedUnread(row["asked"]))
ACTION_REFUSALS["asked-seen"] = lambda state, row: "it has no answer yet" if row and row.get("asked") and row["asked"]["state"] != "answered" else "it is for an answer that is not read"
ACTION_ANSWERS["asked-seen"] = lambda text, about, width: ("the mark", [], "marked as read")


## `n`: the form of a new question. What is typed goes on the standard input of the operation, and it stays for the next form until the question was left with the team.
DIALOGS["asked-ask"] = {"title": "Ask the team", "feeds": "askedask", "first": "words",
                        "controls": ({"name": "about", "kind": "text"},
                                     {"name": "words", "kind": "area", "label": "Your question", "required": "nothing is asked: no words are typed"}),
                        "buttons": (("ok", "Ask"), ("cancel", "Cancel"))}


def askedForm(state, row):
    if any(askedRow["kind"] == "nobody" for askedRow in listedRows(state, pluginPath("activity", "asked")) or ()):
        return "nothing can be asked: no contact is named for this account"
    openDialog(state, "asked-ask", {"about": {"lines": ["The question is from you, as the contact named for your account. The answer comes in What I Asked, here and in the Hub."]},
                                    "words": {"value": state.rows.get("asked:words", "")}}, {"viewKey": viewKeyOf(state)})
    return ""


def submitAsked(state, dialog, button):
    state.rows["asked:words"] = dialogValue(dialog, "words").rstrip("\n")
    askCall(state, "asked-ask", "", callWords("asked-ask", ""), state.rows["asked:words"] + "\n", {"viewKey": dialog["about"]["viewKey"], "screen": state})
    return None


## Left with the team: the form forgets its words, and a box says where the question stands.
def askedAnswered(text, about, width):
    if text.startswith("asked\t"):
        about["screen"].rows.pop("asked:words", None)
        tell(about["screen"], "Your question", ["The team has your question. The answer comes in What I Asked, here and in the Hub."])
    return ("the question", [], "asked: the team answers in What I Asked")


CALLS["asked-ask"] = ["--manager-asked-ask"]
ACTION_HANDLERS["asked-ask"] = askedForm
ACTION_ANSWERS["asked-ask"] = askedAnswered
DIALOG_HANDLERS["asked-ask"] = submitAsked


## The asks for planned work on the board, in the words of the rig portal: the title of the form, and what its words are. The coordinator writes the board, never the screen.
WORK_ASKS = {
    "give": ("Ask for work", "What is to be done"),
    "order": ("Ask for another order", "When or before what it should be done"),
    "withdraw": ("Ask to take it back", "Why it is not needed"),
}
## The states of the board whose items are open, which alone may be asked about.
WORK_OPEN = ("running", "review", "blocked", "pending", "backlog", "parked")
WORK_NO_MEMBER = ("", "Whoever the team chooses")


## The form of one ask. What was typed for the same ask of the same item stands in it again until it was left with the team.
def workForm(workKind):
    def openWork(state, row):
        workItem = "" if workKind == "give" else row["id"][:-3] if row["id"].endswith(".md") else row["id"]
        workKept = "asked:%s:%s" % (workKind, workItem)
        workFill = {"about": {"lines": ([("item", workItem)] if workItem else []) + ["The coordinator of the team decides on it. It stands in What I Asked, here and in the Hub."]},
                    "words": {"value": state.rows.get(workKept, "")}}
        workMembers = memberOptions(state) if workKind == "give" else []
        if workKind == "give":
            workFill["who"] = {"options": [WORK_NO_MEMBER] + (workMembers or [])}
        openDialog(state, "asked-" + workKind, workFill, {"viewKey": viewKeyOf(state), "item": workItem, "keptAt": workKept, "filled": workMembers is not None})
        return ""
    return openWork


## The members into the form of new work, once the list of the team was read.
def fillWork(state, dialog):
    workMembers = memberOptions(state)
    if not dialog["about"]["filled"] and workMembers is not None:
        dialog["about"]["filled"] = True
        dialogControl(dialog, "who")["options"] = [WORK_NO_MEMBER] + workMembers


def submitWork(workKind):
    def sendWork(state, dialog, button):
        workKept = dialog["about"]["keptAt"]
        state.rows[workKept] = dialogValue(dialog, "words").rstrip("\n")
        workSubject = dialogValue(dialog, "who") if workKind == "give" else dialog["about"]["item"]
        askCall(state, "asked-" + workKind, dialog["about"]["item"], callWords("asked-" + workKind) + ([workSubject] if workSubject else []), state.rows[workKept] + "\n",
                {"viewKey": dialog["about"]["viewKey"], "screen": state, "keptAt": workKept})
        return None
    return sendWork


## Left with the coordinator: the form forgets its words, and a box says where the request stands, as in the rig portal.
def workAnswered(workKind):
    def tellWork(text, about, width):
        if text.startswith("asked\t"):
            about["screen"].rows.pop(about["keptAt"], None)
            tell(about["screen"], ASKED_KINDS[workKind], ["The coordinator of the team has your request and decides on it. It is not in the plan yet. You find it in What I Asked."])
        return ("the request", [], "asked: the coordinator decides on it")
    return tellWork


for workKind, (workTitle, workLabel) in WORK_ASKS.items():
    DIALOGS["asked-" + workKind] = {"title": workTitle, "feeds": "asked" + workKind, "first": "words",
                                    "controls": ({"name": "about", "kind": "text"},) + (({"name": "who", "kind": "list", "label": "Member wished"},) if workKind == "give" else ())
                                                + ({"name": "words", "kind": "area", "label": workLabel, "required": "nothing is asked: no words are typed"},),
                                    "buttons": (("ok", "Ask"), ("cancel", "Cancel"))}
    CALLS["asked-" + workKind] = ["--manager-asked-ask", workKind]
    ACTION_HANDLERS["asked-" + workKind] = workForm(workKind)
    ACTION_ANSWERS["asked-" + workKind] = workAnswered(workKind)
    DIALOG_HANDLERS["asked-" + workKind] = submitWork(workKind)
    if workKind != "give":
        ACTION_FITS["asked-" + workKind] = lambda state, row: bool(row and row.get("item") and state.path[-1] in WORK_OPEN)
        ACTION_REFUSALS["asked-" + workKind] = lambda state, row: "only open work can be asked about" if row and row.get("item") else "it is for an item of the board"
DIALOGS["asked-give"]["reads"] = ("list:team",)
DIALOG_FILLS["asked-give"] = fillWork


## The answers that this person has not read, for the box of what needs attention.
def askedNeeds(state):
    if not stuckShown(state, None):
        return False
    askedRows = state.rows.get(pluginLevel("activity", "asked"))
    if askedRows is None:
        return None
    needRows = [held for held in askedRows if held.get("asked") and askedUnread(held["asked"])]
    return [{"id": "answers", "label": "Answers Not Read", "count": len(needRows), "rows": needRows, "place": "@activity/asked", "leaf": needRows[0]["id"] if needRows else None}]


## ---- the plugin: `What I Asked` ----

registerPlugin({
    "name": "asked",
    "apps": ("agents",),
    "rows": {"@activity": (("asked", "What I Asked", "asked-folder", True, "stuckShown"),)},
    "summaries": {"@activity/asked": {"lines": "askedSummary"}},
    "focus": {"@activity/asked": "askedFocus"},
    "reads": {"list:@activity/asked": {"operation": ["--manager-asked-list"], "rows": "asked", "beside": "list:@dashboard", "shown": "stuckShown"}},
    "integrates": {"dashboard": {"needs": ({"ids": ("answers",), "from": "askedNeeds"},)}},
    "commands": (
        {"name": "askedask", "keys": ("n",), "menu": ("view", 3), "label": "~N~ew question", "status": "Ask", "window": "list", "views": ("@activity/asked",),
         "for": "the team", "does": ("action", "asked-ask"), "calls": ("asked-ask",)},
        {"name": "askedseen", "keys": ("v",), "menu": ("view", 3), "label": "~M~ark as read", "status": "Read", "window": "list", "views": ("@activity/asked",),
         "for": "a new answer", "on": ("@activity/asked:asked",), "does": ("action", "asked-seen"), "calls": ("asked-seen",)},
        {"name": "askedoff", "keys": ("d",), "menu": ("view", 3), "label": "~T~ake the request off...", "status": "Take off", "window": "list", "views": ("@activity/asked",),
         "for": "a request about a person", "on": ("@activity/asked:asked",), "does": ("action", "asked-off"), "calls": ("request-drop",)},
        {"name": "askedgive", "keys": ("n",), "menu": ("view", 3), "label": "Ask for ~n~ew work", "status": "Ask", "window": "list", "views": ("@teamdata/board", "@teamdata/board/*"),
         "for": "the plan of the team", "does": ("action", "asked-give"), "calls": ("asked-give",)},
        {"name": "askedorder", "keys": ("o",), "menu": ("view", 3), "label": "Ask for another ~o~rder", "status": "Order", "window": "list", "views": ("@teamdata/board/*",),
         "for": "an open item of the board", "on": ("@teamdata/board/*:item",), "does": ("action", "asked-order"), "calls": ("asked-order",)},
        {"name": "askedwithdraw", "keys": ("d",), "menu": ("view", 3), "label": "Ask to take it ~b~ack", "status": "Take back", "window": "list", "views": ("@teamdata/board/*",),
         "for": "an open item of the board", "on": ("@teamdata/board/*:item",), "does": ("action", "asked-withdraw"), "calls": ("asked-withdraw",)},
    ),
})
