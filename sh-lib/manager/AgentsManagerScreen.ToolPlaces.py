##
## AgentsManagerScreen.ToolPlaces.py -- what the tools of projects bring to the lists of the console: the folder From Tools of Pending Questions, with what waits in every tool, that of the Dashboard, with the panels of each,
## and that of Contacts, with what each knows, which the page of a contact and of a product names too (toolKnownLines). A folder stands only while a tool has something for it. Their reads are `--part-gather`, and the screen knows no tool by its name.
## A part of the manager screen (LocalManagerScreen.py of `myx.distro-.local`): that file executes it, in its own namespace and in the order of its PARTS, and it is never run by itself. It draws an answer as AgentsManagerScreen.Tools.py does.
##

import json
import urllib.parse

FOLDER_WORDS["from-tools"] = "what waits in the tools of the projects"
## The private place of the tools as the read of what waits gave them: they name what else each brings.
TOOLS_OF = "store:tools"


## Why a tool gave nothing for its place, or "" where it did: `gatheredName` is the list its answer has to hold.
def toolPlaceFault(gatheredPart, gatheredName):
    if "answer" not in gatheredPart:
        return gatheredPart["fault"]
    return "" if isinstance(gatheredPart["answer"], dict) and isinstance(gatheredPart["answer"].get(gatheredName, []), list) else "it answered in a form the screen does not know"


## The rows of what the tools brought to a place as a list: a row for each item, in the order it came, then a row for each tool that could not be read.
def toolPlaceRows(gatheredParts, placeName, listName, rowKind):
    itemRows, faultRows = [], []
    for gatheredPart in gatheredParts:
        if not gatheredPart.get(placeName):
            continue
        partFault = toolPlaceFault(gatheredPart, listName)
        for toolEntry in [] if partFault else gatheredPart["answer"].get(listName, []):
            try:
                ## an id may hold a slash, which would break the path of its row
                itemRow = newRow("%s:%s" % (gatheredPart["id"], urllib.parse.quote(str(toolEntry["id"]), safe="")), str(toolEntry["name"]), rowKind)
                ## what an item leads to: the word for it, the kind of its end and the id there
                itemRow["edges"] = [(str(itemEdge["name"]), endKind, str(itemEdge[endKind])) for itemEdge in toolEntry.get("edges") or () for endKind in ("person", "session", "group", "node") if endKind in itemEdge]
            except TOOL_WRONG:
                partFault = "an entry of it is written wrong"
                continue
            itemRow["tool"], itemRow["toolEntry"] = gatheredPart, toolEntry
            itemRow["since"] = toolEntry["since"] if isinstance(toolEntry.get("since"), (int, float)) else 0
            itemRow["tail"] = gatheredPart["name"]
            itemRows.append(itemRow)
        if partFault:
            faultRow = newRow(gatheredPart["id"] + ":", gatheredPart["name"], "tool-fault")
            faultRow["toolFault"] = partFault
            faultRow["tail"] = "not read"
            faultRows.append(faultRow)
    return itemRows, faultRows


## What `--part-gather inbox` printed: the longest waiting first, and those of no known time after them.
def toolWaitLevels(readKey, waitLevel, waitText):
    gatheredParts = json.loads(waitText)["arguments"]["parts"]
    waitRows, faultRows = toolPlaceRows(gatheredParts, "inbox", "entries", "tool-entry")
    return {waitLevel: sorted(waitRows, key=lambda waitRow: waitRow["since"] or float("inf")) + faultRows, TOOLS_OF: gatheredParts}


ROW_FORMS["tool-waits"] = {"parse": toolWaitLevels}


def toolFaultLines(state, faultRow):
    return [looked(cellLine, LEVEL_BAD) for cellLine in wrapToCells("%s could not be read: %s" % (faultRow["label"], faultRow["toolFault"]), max(10, state.viewWidth - 1))]


## The left window of an entry: its answer once it was opened, else what it is, in which tool, since when it waits, what it leads to, and its words.
def toolWaitFocus(state, row):
    if row.get("toolFault"):
        return toolFaultLines(state, row)
    if not row.get("toolEntry"):
        return None
    if state.view["info"] is not None:
        return toolAnswerLines(state, state.view["info"]["blocks"])
    waitWords = str(row["toolEntry"].get("text") or "")
    return ([looked(cellLine, BOLD) for cellLine in wrapToCells(row["label"], max(10, state.viewWidth - 1))]
            + factLines([(factName, factValue) for factName, factValue in (
                ("tool", row["tool"]["name"]), ("note", str(row["toolEntry"].get("note") or "")),
                *((edgeName, endId) for edgeName, endKind, endId in row["edges"]),
                ("waits since", "%s (%s ago)" % (toolValueText(state, row["since"], {"kind": "moment"}), ageText(row["since"], nowEpoch())) if row["since"] else "")) if factValue], state.viewWidth)
            + ([""] + [cellLine for textLine in waitWords.splitlines() for cellLine in (wrapToCells(textLine, max(10, state.viewWidth - 1)) or [""])] if waitWords else []))


## The entries as the folder and the Dashboard show them.
def toolWaitTable(state, waitRows):
    return tableSummaryLines(state, ("NAME", "TOOL", "SINCE", "NOTE"), [[held["label"], held["tool"]["name"], ageText(held["since"], nowEpoch()) if held["since"] else "-", str(held["toolEntry"].get("note") or "")] for held in waitRows],
                             ("key", "enum", "text", "text"))


def toolWaitSummary(state, path, row, form):
    waitRows = listedRows(state, path)
    if waitRows is None:
        return None
    entryRows = [held for held in waitRows if held.get("toolEntry")]
    return (toolWaitTable(state, entryRows) if entryRows else [looked("Nothing waits in the tools of the projects.", BOLD)]) + [faultLine for held in waitRows if held.get("toolFault") for faultLine in toolFaultLines(state, held)]


## How many entries wait, None before that is known.
def toolsWaiting(state):
    waitRows = state.rows.get(pluginLevel("pending", "from-tools"))
    return None if waitRows is None else sum(1 for held in waitRows if held.get("toolEntry"))


## Whether the folder stands in a level: a tool that could not be read is told there too.
def toolRowsHere(state, path):
    return bool(state.rows.get(levelKey(path + ["from-tools"])))


def toolWaitNeeds(state):
    if toolsWaiting(state) is None:
        return None
    needRows = [held for held in state.rows[pluginLevel("pending", "from-tools")] if held.get("toolEntry")]
    return [{"id": "from-tools", "label": "From Tools", "count": len(needRows), "rows": needRows, "table": "toolWaitTable", "since": min([held["since"] for held in needRows if held["since"]] or [0]),
             "place": "@pending/from-tools", "leaf": needRows[0]["id"] if needRows else None}]


## Enter on an entry: the call it names with its values, else the first call of its tool. A call that is described as one that writes asks first, in its form.
def openToolEntry(state, row):
    entryCall = str(row["toolEntry"].get("call") or row["tool"]["start"])
    entryValues = row["toolEntry"].get("values") if row["toolEntry"].get("call") else None
    entryDescribed = next((toolCall for toolCall in row["tool"]["described"] if toolCall["call"] == entryCall and toolCall["mode"] == "write"), None)
    callEntry = {"part": row["tool"]["id"], "name": row["label"], "call": entryCall, "values": dict(entryValues) if isinstance(entryValues, dict) else {}}
    if entryDescribed:
        openToolForm(state, dict(callEntry, fields=entryDescribed["fields"]))
        return ""
    askToolCall(state, callEntry, callEntry["values"])
    return "asked of the tool: %s" % row["label"]


ACTION_HANDLERS["toolentry"] = openToolEntry
## what a tool knows opens only where it names a call
ACTION_FITS["toolentry"] = lambda state, row: bool(row and row.get("toolEntry") and (row["kind"] == "tool-entry" or row["toolEntry"].get("call")))


## ---- what the tools know ----

## What `--part-gather directory` printed.
def toolKnownLevels(readKey, knownLevel, knownText):
    itemRows, faultRows = toolPlaceRows(json.loads(knownText)["arguments"]["parts"], "directory", "nodes", "tool-node")
    return {knownLevel: itemRows + faultRows}


ROW_FORMS["tool-nodes"] = {"parse": toolKnownLevels}


def toolKnownSummary(state, path, row, form):
    knownRows = listedRows(state, path)
    if knownRows is None:
        return None
    itemRows = [held for held in knownRows if held.get("toolEntry")]
    return (tableSummaryLines(state, ("NAME", "TOOL", "LEADS TO", "NOTE"), [[held["label"], held["tool"]["name"], ", ".join("%s: %s" % (edgeName, endId) for edgeName, endKind, endId in held["edges"]) or "-", str(held["toolEntry"].get("note") or "")]
                                                                            for held in itemRows], ("key", "enum", "text", "text")) if itemRows else []) + [faultLine for held in knownRows if held.get("toolFault") for faultLine in toolFaultLines(state, held)]


## The lines a contact (`person`) or a product (`group`) has on its page for what the tools know of it; none where nothing leads to it.
def toolKnownLines(state, endWanted, idWanted):
    knownCells = [[held["label"], held["tool"]["name"], edgeName, str(held["toolEntry"].get("note") or "")] for held in state.rows.get(pluginLevel("contacts", "from-tools")) or ()
                  for edgeName, endKind, endId in held.get("edges", ()) if (endKind, endId) == (endWanted, idWanted)]
    return headingLines("Known In The Tools") + tableSummaryLines(state, ("NAME", "TOOL", "HOW", "NOTE"), knownCells, ("key", "enum", "text", "text")) if knownCells else []


## ---- the panels ----

## What `--part-gather dashboard` printed: a row for each tool that brings panels, which leads to that tool.
def toolPanelLevels(readKey, panelLevel, panelText):
    panelRows = []
    for gatheredPart in json.loads(panelText)["arguments"]["parts"]:
        if gatheredPart.get("dashboard"):
            panelRow = newRow(gatheredPart["id"], gatheredPart["name"], "tool-panels")
            panelRow["toolFault"] = toolPlaceFault(gatheredPart, "blocks")
            panelRow["toolBlocks"] = [] if panelRow["toolFault"] else gatheredPart["answer"].get("blocks", [])
            panelRow["tail"] = "not read" if panelRow["toolFault"] else ""
            panelRow["link"] = "@tools"
            panelRow["leaf"] = gatheredPart["id"]
            panelRows.append(panelRow)
    return {panelLevel: panelRows}


ROW_FORMS["tool-panels"] = {"parse": toolPanelLevels}


def toolPanelFocus(state, row):
    if "toolBlocks" not in row:
        return None
    return toolFaultLines(state, row) if row["toolFault"] else toolAnswerLines(state, row["toolBlocks"])


## The panels of every tool, each under its name.
def toolPanelSummary(state, path, row, form):
    panelRows = listedRows(state, path)
    if panelRows is None:
        return None
    return [panelLine for panelRow in panelRows for panelLine in [looked(panelRow["label"], BOLD)] + toolPanelFocus(state, panelRow) + [""]] or [looked("No tool brings panels.", BOLD)]


def toolPanelsHere(state, path):
    return any(heldPart.get("dashboard") for heldPart in state.rows.get(TOOLS_OF) or ())


## ---- the plugin: `From Tools` ----

registerPlugin({
    "name": "toolplaces",
    "apps": ("agents",),
    "rows": {"@pending": (("from-tools", "From Tools", "tool-waits-folder", True, "toolRowsHere"),), "@contacts": (("from-tools", "From Tools", "tool-nodes-folder", True, "toolRowsHere"),), "@dashboard": (("from-tools", "From Tools", "dashboard-group", True, "toolPanelsHere"),)},
    "counted": {"@pending/from-tools": "toolsWaiting"},
    "integrates": {"dashboard": {"needs": ({"ids": ("from-tools",), "from": "toolWaitNeeds"},)}},
    "summaries": {"@pending/from-tools": {"lines": "toolWaitSummary"}, "@contacts/from-tools": {"lines": "toolKnownSummary"}, "@dashboard/from-tools": {"lines": "toolPanelSummary"}},
    "focus": {"@pending/from-tools": "toolWaitFocus", "@contacts/from-tools": "toolWaitFocus", "@dashboard/from-tools": "toolPanelFocus"},
    ## each read runs a program of every tool, so it has a long period of its own, and it is due only while something that shows it is shown
    "reads": {"list:@pending/from-tools": {"operation": ["--part-gather", "inbox"], "rows": "tool-waits", "kind": "toolwaits", "period": 300, "beside": ("list:@dashboard", "list:@pending")},
              "list:@contacts/from-tools": {"operation": ["--part-gather", "directory"], "rows": "tool-nodes", "kind": "toolnodes", "period": 300, "beside": ("list:@contacts", "list:@products")},
              "list:@dashboard/from-tools": {"operation": ["--part-gather", "dashboard"], "rows": "tool-panels", "kind": "toolpanels", "period": 300}},
    "commands": (
        {"name": "toolentry", "keys": ("ENTER",), "menu": ("view", 3), "label": "~O~pen it", "status": "Open", "views": ("@pending/from-tools", "@contacts/from-tools"),
         "for": "what waits in a tool", "on": ("@pending/from-tools:tool-entry", "@contacts/from-tools:tool-node"), "only": True, "enters": True, "says": "open", "does": ("action", "toolentry")},
        {"name": "toolpanels", "keys": ("ENTER",), "menu": ("view", 3), "label": "~G~o to the tool", "status": "Go to", "views": ("@dashboard/from-tools",),
         "for": "the panels of a tool", "on": ("@dashboard/from-tools:tool-panels",), "only": True, "enters": True, "says": "go to the tool", "does": ("action", "golink")},
    ),
})
