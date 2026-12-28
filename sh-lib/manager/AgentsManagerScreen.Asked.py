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


## What `--manager-asked-list` printed, a row an ask, the newest first, or the one row that says that nobody is named for the account. Each field of an ask is the inside of a JSON string.
def askedLevels(readKey, askedLevel, askedText):
    askedRows = []
    for askedLine in askedText.splitlines():
        askedFields = askedLine.split("\t")
        if askedFields[0] == "nobody" and len(askedFields) >= 2:
            askedRows.append(newRow(askedFields[1], "Nobody is named here", "nobody", False, askedFields))
        elif askedFields[0] == "row" and len(askedFields) >= 10:
            askedHeld = dict(zip(("id", "kind", "title", "text", "asked", "state", "answer", "answered", "by"), (json.loads('"%s"' % askedField) for askedField in askedFields[1:])))
            askedRow = newRow(askedHeld["id"], askedHeld["title"], "asked", False, list(askedHeld.values()))
            askedRow["asked"] = askedHeld
            askedRow["tail"] = askedHeld["state"]
            askedRows.append(askedRow)
    return {askedLevel: askedRows}


ROW_FORMS["asked"] = {"parse": askedLevels}


## That nobody is named for the account at this console, and the operation of the owner that names one.
def askedNobody(state, accountName):
    return wrapToCells("No contact is named for the account %s, or more than one is, so what you asked cannot be found. An owner names one:" % accountName, max(10, state.viewWidth - 1)) + [
        "DistroAgentsContacts.fn.sh --collect-contact", "  --id <contact> --keyword login:" + accountName]


## The left window for the ask selected: its facts, then the words and the answer whole.
def askedFocus(state, row):
    if row["kind"] == "nobody":
        return askedNobody(state, row["id"])
    if not row.get("asked"):
        return None
    askedHeld = row["asked"]
    askedLines = factLines([(factName, factValue) for factName, factValue in (
        ("kind", ASKED_KINDS.get(askedHeld["kind"], askedHeld["kind"])),
        ("where it stands", ASKED_STATES.get(askedHeld["state"], askedHeld["state"])),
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
                             [[held["asked"]["asked"], held["label"], ASKED_KINDS.get(held["asked"]["kind"], held["asked"]["kind"]), ASKED_STATES.get(held["asked"]["state"], held["asked"]["state"])]
                              for held in askedRows], ("key", "text", "enum", "enum"))


## ---- the plugin: `What I Asked` ----

registerPlugin({
    "name": "asked",
    "apps": ("agents",),
    "rows": {"@activity": (("asked", "What I Asked", "asked-folder", True, "stuckShown"),)},
    "summaries": {"@activity/asked": {"lines": "askedSummary"}},
    "focus": {"@activity/asked": "askedFocus"},
    "reads": {"list:@activity/asked": {"operation": ["--manager-asked-list"], "rows": "asked"}},
})
