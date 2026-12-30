##
## AgentsManagerScreen.Search.py -- the root Search: one line of words looked up in the names, the documents, the talk and the commands of the rig, each kind under its heading, as the rig portal finds them.
## A part of the manager screen (LocalManagerScreen.py of `myx.distro-.local`): that file executes it, in its own namespace and in the
## order of its PARTS, and it is never run by itself.
##

import json

## Each kind of find, as `--manager-search` names it, and its heading.
SEARCH_KINDS = (("names", "People, projects and sessions"), ("documents", "Documents"), ("talk", "Talk"), ("help", "Commands"))
## The words searched last are kept under this key of the screen's rows, for the reads and for the page.
SEARCH_OF = "search-words"
FOLDER_WORDS["search"] = "one search over the names, the documents, the talk and the commands"


## What `--manager-search` printed: the finds of one kind as rows, with whether more were left out, or None where the person may not search it.
def searchLevels(readKey, searchLevel, searchText):
    if not searchText.strip():
        return {searchLevel: [None]}
    searchKind, searchFrame = searchLevel.rpartition("/")[2], json.loads(searchText)["arguments"]
    searchRows = []
    for searchIndex, searchFind in enumerate(searchFrame["entries"]):
        findLabel, findTail = {"names": lambda: (searchFind["name"], searchFind["kind"]), "documents": lambda: (searchFind["source"].rpartition("/")[2], searchFind["section"]),
                               "talk": lambda: (" ".join(searchFind["text"].split()), searchFind["member"]), "help": lambda: (searchFind["name"], searchFind["project"])}[searchKind]()
        searchRow = newRow("%s:%s" % (searchKind, "%s:%s" % (searchFind["kind"], searchFind["id"]) if searchKind == "names" else searchIndex), findLabel, "search-" + searchKind)
        searchRow["search"], searchRow["tail"] = searchFind, findTail
        searchRows.append(searchRow)
    return {searchLevel: searchRows + ([newRow(searchKind + ":more", "More were found: add a word", "search-more")] if searchFrame["more"] else [])}


ROW_FORMS["search"] = {"parse": searchLevels}


def searchWords(state):
    return [state.rows.get(SEARCH_OF, "")]


## The rows of the page: the heading of each kind with its number, or with its state, and its finds.
def searchRows(state, path):
    searchGroups = []
    for searchKind, searchHead in SEARCH_KINDS if SEARCH_OF in state.rows else ():
        kindLevel = pluginLevel("search", searchKind)
        kindRows = state.rows.get(kindLevel)
        if kindRows == [None]:
            continue
        kindSays = ": not searched" if state.failed.get("list:" + kindLevel) else ": searching" if kindRows is None else " [%d]" % len([kindRow for kindRow in kindRows if kindRow["kind"] != "search-more"]) if kindRows else ": nothing found"
        searchGroups.append((newRow(searchKind, searchHead + kindSays, "search-head"), kindRows or []))
    return groupedRows(searchGroups)


## What was searched, and for each kind that failed its reason in full, once where one reason holds for several.
def searchSummary(state, path, row, form):
    if SEARCH_OF not in state.rows:
        return [looked("Nothing was searched yet.", BOLD), "Enter on the first line takes the words. All of them have to stand in a find. A question is looked up in the documents by its own words."]
    kindFaults = {}
    for searchKind, searchHead in SEARCH_KINDS:
        kindFault = state.failed.get("list:" + pluginLevel("search", searchKind))
        if kindFault:
            kindFaults.setdefault(kindFault.rpartition("ERROR: --manager-search: ")[2], []).append(searchHead)
    return [looked("Searched: " + state.rows[SEARCH_OF], BOLD), "", "Enter on the first line takes other words.", "Jira and Confluence looks up the same words once you open it."] + [
        faultLine for faultSays, faultHeads in kindFaults.items() for faultLine in ("", looked("Not searched: " + ", ".join(faultHeads), BOLD), faultSays)]


## The left window of a find: what the search knows of it.
def searchFocus(state, row):
    if not row.get("search"):
        return searchSummary(state, state.path, row, None)
    searchFind = row["search"]
    if row["kind"] == "search-names":
        return [looked(searchFind["name"], BOLD)] + factLines([("what", searchFind["kind"]), ("id", searchFind["id"])] + ([("tier", searchFind["note"])] if searchFind["note"] else []), state.viewWidth)
    if row["kind"] == "search-documents":
        return [looked(row["label"], BOLD)] + factLines([("stands in", searchFind["source"]), ("section", searchFind["section"])], state.viewWidth) + [""] + viewKindLines(state, {"kind": "markdown", "text": searchFind["snippet"]})
    if row["kind"] == "search-talk":
        return [looked(searchFind["member"], BOLD)] + factLines([("said", toolValueText(state, searchFind["since"], {"kind": "moment"})), ("session", searchFind["device"])], state.viewWidth) + [""] + viewKindLines(state, {"kind": "markdown", "text": searchFind["text"]})
    return [looked(searchFind["name"], BOLD)] + factLines([("project", searchFind["project"])], state.viewWidth) + ["", searchFind["summary"], "", "Its whole help stands in Manuals, under the commands."]


## Enter on the first line: the form that takes the words.
DIALOGS["search-words"] = {"title": "Search", "feeds": "searchask", "first": "words",
                           "controls": ({"name": "words", "kind": "input", "label": "Words, or a question", "required": "nothing is searched: no words are typed"},),
                           "buttons": (("search", "Search"), ("cancel", "Cancel"))}


def searchAsk(state, row):
    openDialog(state, "search-words", {"words": {"value": state.rows.get(SEARCH_OF, "")}})
    return ""


## The finds and the failures of the words before are not those of these words. Jira and Confluence get the same words, and are asked once their page is opened.
def submitSearch(state, dialog, button):
    typedWords = dialogValue(dialog, "words").strip()
    if not 3 <= len(typedWords) <= 200:
        return "nothing is searched: it takes 3 to 200 characters"
    state.rows[SEARCH_OF] = state.rows[OUTSIDE_OF] = typedWords
    for searchLevel in [pluginLevel("outside")] + [pluginLevel("search", searchKind) for searchKind, searchHead in SEARCH_KINDS]:
        state.rows.pop(searchLevel, None)
        state.failed.pop("list:" + searchLevel, None)
        state.forced.add("list:" + searchLevel)
    return ""


## Enter on a name or on talk: the screen goes to the thing itself, in the place that holds it.
SEARCH_PLACES = {"contact": "@contacts", "organisation": "@contacts", "member": "@team", "product": "@products"}


def searchOpen(state, row):
    searchFind = row["search"]
    if row["kind"] == "search-names" and searchFind["kind"] != "session":
        return goLink(state, {"link": SEARCH_PLACES[searchFind["kind"]], "leaf": searchFind["id"]})
    return stuckOpen(state, {"stuck": {"kind": "session", "id": searchFind["device"] if row["kind"] == "search-talk" else searchFind["id"]}})


ACTION_HANDLERS["search-open"] = searchOpen
ACTION_FITS["search-open"] = lambda state, row: bool(row and row.get("search") and row["search"].get("kind") != "workspace")
ACTION_REFUSALS["search-open"] = lambda state, row: "it is the workspace you are in"
DIALOG_HANDLERS["search-words"] = submitSearch
ACTION_HANDLERS["searchask"] = searchAsk


## ---- the plugin: `Search` ----

registerPlugin({
    "name": "search",
    "apps": ("agents",),
    "mount": "magic-team",
    "root": {"id": "search", "label": "Search", "group": "team",
             "when": {"shown": "teamDataHere", "says": "no team data is configured for this workspace"}},
    "rows": {"search": (("ask", "Search...", "search-ask", False),)},
    "derived": {"search": "searchRows"},
    "summaries": {"search": {"lines": "searchSummary"}},
    "focus": {"search": "searchFocus"},
    "reads": {
        ## Only words typed are searched, each kind by itself, so that a slow one holds back no other.
        "list:search": {"from": "list:search/names", "also": ("list:search/documents", "list:search/talk", "list:search/help")},
        "list:search/names": {"operation": ["--manager-search", "names"], "extra": "searchWords", "rows": "search", "demand": True},
        "list:search/documents": {"operation": ["--manager-search", "documents"], "extra": "searchWords", "rows": "search", "demand": True},
        "list:search/talk": {"operation": ["--manager-search", "talk"], "extra": "searchWords", "rows": "search", "demand": True},
        "list:search/help": {"operation": ["--manager-search", "help"], "extra": "searchWords", "rows": "search", "demand": True},
    },
    "commands": (
        {"name": "searchask", "keys": ("ENTER",), "menu": ("view", 3), "label": "~S~earch the rig", "status": "Search", "window": "list", "views": ("search",),
         "for": "the line of the search", "on": ("search:search-ask",), "only": True, "asks": True, "does": ("action", "searchask")},
        {"name": "search-open", "keys": ("ENTER",), "menu": ("view", 3), "label": "~O~pen what was found", "status": "Open", "window": "list", "views": ("search",),
         "for": "a name or talk that was found", "on": ("search:search-names", "search:search-talk"), "only": True, "does": ("action", "search-open")},
    ),
})
