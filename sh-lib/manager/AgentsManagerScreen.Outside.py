##
## AgentsManagerScreen.Outside.py -- the root Jira and Confluence: one line of words looked up in both sites, and a find shown with its facts, its text and its comments, as the rig portal shows it.
## A part of the manager screen (LocalManagerScreen.py of `myx.distro-.local`): that file executes it, in its own namespace and in the
## order of its PARTS, and it is never run by itself.
##

import json
import re

OUTSIDE_NAMES = {"jira": "Jira", "confluence": "Confluence"}
## The words searched last are kept under this key of the screen's rows, for the read of the list and for the page.
OUTSIDE_OF = "outside-words"
FOLDER_WORDS["outside"] = "search in Jira and Confluence, and the tasks and pages found"


## What `--manager-outside-search` printed: the finds of each site as rows, and one row that says why for a site that gave none.
def outsideLevels(readKey, outsideLevel, outsideText):
    outsideRows = []
    for outsideLine in outsideText.splitlines():
        outsideFields = outsideLine.split("\t")
        if outsideFields[0] == "refused":
            sourceName, outsideSays, outsideFinds = outsideFields[1], outsideFields[2].replace(outsideFields[1] + " ", "", 1), []
        else:
            outsideFrame = json.loads(outsideFields[1])["arguments"]
            sourceName, outsideFinds = outsideFrame["source"], outsideFrame["entries"]
            outsideSays = "nothing found" if outsideFrame["isServed"] else "this rig has no account there"
        if not outsideFinds:
            outsideRows.append(newRow(sourceName, "%s: %s" % (OUTSIDE_NAMES[sourceName], outsideSays), "outside-none"))
        for outsideFind in outsideFinds:
            outsideRow = newRow("%s/%s" % (sourceName, outsideFind["id"]), outsideFind["name"], "outside-find")
            outsideRow["outside"], outsideRow["tail"] = outsideFind, OUTSIDE_NAMES[sourceName]
            outsideRows.append(outsideRow)
    return {outsideLevel: outsideRows}


ROW_FORMS["outside"] = {"parse": outsideLevels}
VIEW_FORMS["outside-read"] = dict(formRow("outside-read", lambda outsideText: json.loads(outsideText)["arguments"], "always"), fills="info")


def outsideWords(state):
    return [state.rows.get(OUTSIDE_OF, "")]


## A moment as a site writes it, in the time of this computer; a zone with no colon is not read by every Python the screen runs on.
def outsideMoment(state, sinceText):
    return toolValueText(state, re.sub(r"([+-]\d\d)(\d\d)$", r"\1:\2", sinceText), {"kind": "moment"})


## The page: what was searched and what each site found, or how a search starts.
def outsideSummary(state, path, row, form):
    outsideRows = state.rows.get(pluginLevel("outside"))
    if outsideRows is None and OUTSIDE_OF in state.rows:
        searchFailed = state.failed.get("list:" + pluginLevel("outside"))
        return [looked("%s: %s" % ("Not searched" if searchFailed else "Searching", state.rows[OUTSIDE_OF]), BOLD)] + ([searchFailed] if searchFailed else [])
    if outsideRows is None:
        return [looked("Nothing was searched yet.", BOLD), "Enter on the first line takes the words. Both sites are asked, with the account of this rig."]
    return [looked("Searched: " + state.rows[OUTSIDE_OF], BOLD), ""] + tableSummaryLines(
        state, ("WHERE", "NAME", "WHAT", "CHANGED"),
        [[outsideRow["tail"], outsideRow["label"], outsideRow["outside"]["note"], outsideMoment(state, outsideRow["outside"]["since"])] if outsideRow["kind"] == "outside-find" else [OUTSIDE_NAMES[outsideRow["id"]], outsideRow["label"].partition(": ")[2], "", ""]
         for outsideRow in outsideRows], ("enum", "key", "text", "text"))


## The left window of a find: its facts and its address, its text, and its comments. Until its read has come, what the list knows of it.
def outsideFocus(state, row):
    if row["kind"] != "outside-find":
        return outsideSummary(state, state.path, row, None)
    outsideFind, outsideInfo = row["outside"], state.view["info"]
    if not outsideInfo:
        readFailed = state.failed.get("view:" + viewKeyOf(state))
        return [looked(outsideFind["name"], BOLD)] + factLines([("what", outsideFind["note"]), ("address", outsideFind["link"])], state.viewWidth) + [
            "", "its text could not be read: %s" % readFailed if readFailed else "its text is being read"]
    outsideLines = [looked(outsideInfo["name"], BOLD)] + factLines([(factName, factValue) for factName, factValue in (
        ("kind", outsideInfo["kind"]), ("state", outsideInfo["state"]), ("assignee", outsideInfo["person"]), ("version", str(outsideInfo["version"])),
        ("changed", outsideMoment(state, outsideInfo["since"])), ("address", outsideFind["link"])) if factValue], state.viewWidth)
    if outsideInfo["text"]:
        outsideLines += [""] + viewKindLines(state, {"kind": "markdown", "text": outsideInfo["text"]})
    if outsideInfo["isCut"]:
        outsideLines += ["", "The text is longer. The rest stands at its address."]
    if outsideInfo["said"]:
        outsideLines += headingLines("Comments")
    for saidIndex, saidHeld in enumerate(outsideInfo["said"]):
        outsideLines += [""] * (saidIndex > 0) + [looked("%s, %s" % (saidHeld["member"], outsideMoment(state, saidHeld["since"])), BOLD)] + viewKindLines(state, {"kind": "markdown", "text": saidHeld["text"]})
    if outsideInfo["isSaidCut"]:
        outsideLines += ["", "Older comments stand at its address."]
    return outsideLines


## Enter on the first line: the form that takes the words.
DIALOGS["outside-search"] = {"title": "Search Jira and Confluence", "feeds": "outsideask", "first": "words",
                             "controls": ({"name": "words", "kind": "input", "label": "Words, or a question", "required": "nothing is searched: no words are typed"},),
                             "buttons": (("search", "Search"), ("cancel", "Cancel"))}


def outsideAsk(state, row):
    openDialog(state, "outside-search", {"words": {"value": state.rows.get(OUTSIDE_OF, "")}})
    return ""


def submitOutsideSearch(state, dialog, button):
    typedWords = dialogValue(dialog, "words").strip()
    if not 3 <= len(typedWords) <= 200:
        return "nothing is searched: it takes 3 to 200 characters"
    state.rows[OUTSIDE_OF] = typedWords
    state.noticeOf = "list:" + pluginLevel("outside")
    ## the finds and the failure of the words before are not those of these words
    state.rows.pop(pluginLevel("outside"), None)
    state.failed.pop(state.noticeOf, None)
    state.forced.add(state.noticeOf)
    state.notice = "searching Jira and Confluence: %s" % typedWords
    return ""


DIALOG_HANDLERS["outside-search"] = submitOutsideSearch
ACTION_HANDLERS["outsideask"] = outsideAsk


## ---- the plugin: `Jira and Confluence` ----

registerPlugin({
    "name": "outside",
    "apps": ("agents",),
    "mount": "magic-team",
    "root": {"id": "outside", "label": "Jira and Confluence", "group": "team",
             "when": {"shown": "teamDataHere", "says": "no team data is configured for this workspace"}},
    "rows": {"outside": (("ask", "Search...", "outside-ask", False),)},
    "summaries": {"outside": {"lines": "outsideSummary"}},
    "focus": {"outside": "outsideFocus"},
    "reads": {
        ## Each search and each document goes out to a site: only a search typed is sent, and a document is read once, when it is selected.
        "list:outside": {"operation": ["--manager-outside-search"], "extra": "outsideWords", "rows": "outside", "demand": True},
        "view:outside:outside-find": {"operation": ["--manager-outside-read", "{id}"], "rows": "outside-read", "once": True},
    },
    "commands": (
        {"name": "outsideask", "keys": ("ENTER",), "menu": ("view", 3), "label": "~S~earch Jira and Confluence", "status": "Search", "window": "list", "views": ("outside",),
         "for": "the line of the search", "on": ("outside:outside-ask",), "only": True, "asks": True, "does": ("action", "outsideask")},
    ),
})
