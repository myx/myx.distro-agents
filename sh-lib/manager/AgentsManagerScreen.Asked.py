##
## AgentsManagerScreen.Asked.py -- the folder What I Asked of Activity: what the person at this console asked the team in the rig portal, and what came of it.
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


## ---- the plugin: `What I Asked` ----

registerPlugin({
    "name": "asked",
    "apps": ("agents",),
    "rows": {"@activity": (("asked", "What I Asked", "asked-folder", True, "stuckShown"),)},
    "summaries": {"@activity/asked": {"lines": "askedSummary"}},
    "focus": {"@activity/asked": "askedFocus"},
    "reads": {"list:@activity/asked": {"operation": ["--manager-asked-list"], "rows": "asked"}},
    "commands": (
        {"name": "askedseen", "keys": ("v",), "menu": ("view", 3), "label": "~M~ark as read", "status": "Read", "window": "list", "views": ("@activity/asked",),
         "for": "a new answer", "on": ("@activity/asked:asked",), "does": ("action", "asked-seen"), "calls": ("asked-seen",)},
    ),
})
