##
## AgentsManagerScreen.Planning.py -- the root Planning and Progress: the planning documents of the team's vault, how much
## each has done, and the main points of its next work.
## A part of the manager screen (LocalManagerScreen.py of `myx.distro-.local`): that file executes it, in its own namespace and in the
## order of its PARTS, and it is never run by itself.
##

## ---- the planning documents of the vault: `Planning and Progress` ----

## The levels of a `planning-items` read: one TAB row per vault document, `name type status done total count points...`.
def planningItemLevels(readKey, level, text):
    rows = []
    for line in text.splitlines():
        fields = line.split("\t")
        if len(fields) < 6 or not fields[5].isdigit():
            continue
        pointCount = int(fields[5])
        if len(fields) < 6 + pointCount:
            continue
        itemName = fields[0]
        row = newRow(itemName, itemName[:-3] if itemName.endswith(".md") else itemName, "planning-item", False, fields[:6])
        row["planning"] = {"name": itemName, "type": fields[1], "status": fields[2], "done": fields[3],
                           "total": fields[4], "count": pointCount, "points": fields[6:6 + pointCount]}
        rows.append(row)
    return {level: rows}


ROW_FORMS["planning-items"] = {"parse": planningItemLevels}


## The old epic list, kept for the epic subsection's `--epic-list`: one `<item name> <n> sections` line per epic item.
def epicSectionLevels(readKey, level, text):
    rows = []
    for line in text.splitlines():
        fields = line.split()
        if len(fields) != 3 or fields[2] != "sections" or not fields[1].isdigit():
            continue
        epicName = fields[0]
        row = newRow(epicName, epicName[:-3], "planning-item", False, fields)
        row["planning"] = {"name": epicName, "type": "epic-blueprint", "status": "unknown", "done": "-",
                           "total": "-", "count": 0, "points": []}
        rows.append(row)
    return {level: rows}


ROW_FORMS["epics"] = {"parse": epicSectionLevels}

## The board's display states, in the order AgentsTools.BoardStates gives them.
PLANNING_BOARD_STATES = ("running", "review", "blocked", "pending", "backlog", "parked", "retained", "processed", "archived")


## The planning documents under the root, Epics and sprints, and Planning documents: live only at the root and every
## one not closed under a kind's subsection. None until the typed reads answer; the epic list stays a second view.
def planningRows(state, path):
    blueprintRows = state.rows.get(pluginLevel("planning"))
    planRows = state.rows.get(pluginLevel("planning", "plans"))
    if blueprintRows is None or planRows is None:
        return None
    rows = blueprintRows + planRows
    if path and path[-1] == "epics":
        return [item for item in rows if item["planning"]["status"] != "closed"]
    if path and path[-1] == "plans":
        return [item for item in planRows if item["planning"]["status"] != "closed"]
    return [item for item in rows if item["planning"]["status"] in ("preparing", "running", "done")]


## The page summary: the planning documents' table, and at the root the board's census by state.
def planningSummary(state, path, row, form):
    rows = listedRows(state, path)
    if rows is None:
        return None
    if not rows:
        lines = [looked("The vault holds no epic item.", BOLD)]
    else:
        lines = tableSummaryLines(state, ("DOCUMENT", "DONE", "MAIN POINTS", "COUNT"),
                                  [[item["label"], "%s/%s" % (item["planning"]["done"], item["planning"]["total"])
                                    if item["planning"]["done"] != "-" else "-",
                                    " | ".join(item["planning"]["points"]) or "-", str(item["planning"]["count"])] for item in rows],
                                  ("key", "enum", "text", "enum"))
    if path == pluginPath("planning"):
        censusRows = state.rows.get(pluginLevel("teamdata", "board"))
        if censusRows is not None:
            censusCounts = dict((item["id"], item["folder"]["items"]) for item in censusRows if item.get("folder"))
            lines += headingLines("Board items by state")
            lines += compactTable(state, ("STATE", "ITEMS"),
                                  [[itemState, censusCounts.get(itemState, "0")] for itemState in PLANNING_BOARD_STATES],
                                  ("enum", "enum"), state.viewWidth)
    return lines


## ---- the plugin: `Planning and Progress` ----

registerPlugin({
    "name": "planning",
    "apps": ("agents",),
    "mount": "magic-team",
    "root": {"id": "planning", "label": "Planning and Progress", "go": "Planning and Pr~o~gress", "group": "team",
             "when": {"shown": "teamDataHere", "says": "no team data is configured for this workspace"}},
    "rows": {"planning": (("epics", "Epics and sprints", "planning-section", True), ("plans", "Planning documents", "planning-section", True))},
    "summaries": {"planning": {"lines": "planningSummary"}, "planning/epics": {"lines": "planningSummary"}, "planning/plans": {"lines": "planningSummary"}},
    "derived": {"planning": "planningRows", "planning/epics": "planningRows", "planning/plans": "planningRows"},
    "integrates": {"markdown": {"on": ("planning:planning-item", "planning/epics:planning-item", "planning/plans:planning-item")}},
    "reads": {
        ## The live list, one read for each planning type; their rows feed both this root and its epics subsection.
        "list:planning": {"operation": ["--vault-item-list", "epic-blueprint"], "rows": "planning-items", "kind": "planning-blueprint",
                          "also": ("list:planning/plans", "list:planning/epics", "list:@teamdata/board")},
        "list:planning/plans": {"operation": ["--vault-item-list", "planning"], "rows": "planning-items", "kind": "planning-plans"},
        "list:planning/epics": {"operation": ["--epic-list"], "rows": "epics", "kind": "epics",
                               "also": ("list:planning", "list:planning/plans")},
        ## One document whole for the selected row: the root and each kind's subsection have their own place.
        "view:planning:planning-item": {"operation": ["--get-vault-item", "{id}"], "once": True},
        "view:planning/epics:planning-item": {"operation": ["--get-vault-item", "{id}"], "once": True},
        "view:planning/plans:planning-item": {"operation": ["--get-vault-item", "{id}"], "once": True},
    },
})
