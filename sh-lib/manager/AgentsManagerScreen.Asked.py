##
## AgentsManagerScreen.Asked.py -- the folder What I Asked of Activity: what the person at this console asked the team, here or in the rig portal, what came of it, and a new question.
## A part of the manager screen (LocalManagerScreen.py of `myx.distro-.local`): that file executes it, in its own namespace and in the
## order of its PARTS, and it is never run by itself.
##

import json

## Each kind and each state of an ask, in the words of the rig portal.
ASKED_KINDS = {"question": "Question", "give": "Work asked for", "order": "Another order of work", "withdraw": "Work to take back"}
ASKED_STATES = {"open": "Waiting to be taken up", "taken": "Taken up, no answer yet", "answered": "Answered"}
FOLDER_WORDS["asked"] = "what you asked the team in the Hub, where it stands, and the answers"


## An answer is new until this person says it was read, here or in the rig portal.
def askedUnread(askedHeld):
    return askedHeld["state"] == "answered" and askedHeld["seen"] != "yes"


def askedWhere(askedHeld):
    return "Answered, not read" if askedUnread(askedHeld) else ASKED_STATES.get(askedHeld["state"], askedHeld["state"])


## What `--manager-asked-list` printed, a row an ask, the newest first, or the one row that says that nobody is named for the account. Each field of an ask is the inside of a JSON string.
def askedLevels(readKey, askedLevel, askedText):
    askedRows = []
    for askedLine in askedText.splitlines():
        askedFields = askedLine.split("\t")
        if askedFields[0] == "nobody" and len(askedFields) >= 2:
            askedRows.append(newRow(askedFields[1], "Nobody is named here", "nobody", False, askedFields))
        elif askedFields[0] == "row" and len(askedFields) >= 11:
            askedHeld = dict(zip(("id", "kind", "title", "text", "asked", "state", "answer", "answered", "by", "seen"), (json.loads('"%s"' % askedField) for askedField in askedFields[1:])))
            askedRow = newRow(askedHeld["id"], askedHeld["title"], "asked", False, list(askedHeld.values()))
            askedRow["asked"] = askedHeld
            askedRow["tail"] = "not read" if askedUnread(askedHeld) else askedHeld["state"]
            askedRows.append(askedRow)
    return {askedLevel: askedRows}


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
        ("kind", ASKED_KINDS.get(askedHeld["kind"], askedHeld["kind"])),
        ("where it stands", askedWhere(askedHeld)),
        ("asked", askedHeld["asked"]),
        ("answered on", askedHeld["answered"]),
        ("answered by", askedHeld["by"]))], state.viewWidth)
    for partTitle, partText in (("Your words", askedHeld["text"]), ("The answer", askedHeld["answer"])):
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
    askCall(state, "asked-ask", "", callWords("asked-ask", ""), state.rows["asked:words"] + "\n", {"viewKey": dialog["about"]["viewKey"], "kept": state.rows})
    return None


def askedAnswered(text, about, width):
    if text.startswith("asked\t"):
        about["kept"].pop("asked:words", None)
    return ("the question", [], "asked: the team answers in What I Asked")


CALLS["asked-ask"] = ["--manager-asked-ask"]
ACTION_HANDLERS["asked-ask"] = askedForm
ACTION_ANSWERS["asked-ask"] = askedAnswered
DIALOG_HANDLERS["asked-ask"] = submitAsked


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
    ),
})
