##
## AgentsManagerScreen.Planning.py -- the root Planning and Progress: the team's vault planning documents and proposals,
## its grooming and daily current-goals notes, its backlog and sketch files, its closed documents, how much each has done and its main points.
## A part of the manager screen (LocalManagerScreen.py of `myx.distro-.local`): that file executes it, in its own namespace and in the
## order of its PARTS, and it is never run by itself.
##

## ---- the planning documents of the vault: `Planning and Progress` ----

## The levels of a `planning-items` read: one TAB row per vault document, `name type status done total count points... [title]`.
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
        itemTitle = fields[6 + pointCount] if len(fields) > 6 + pointCount else ""
        row = newRow(itemName, itemTitle or (itemName[:-3] if itemName.endswith(".md") else itemName), "planning-item", False, fields[:6])
        row["planning"] = {"name": itemName, "type": fields[1], "status": fields[2], "done": fields[3],
                           "total": fields[4], "count": pointCount, "points": fields[6:6 + pointCount]}
        rows.append(row)
    return {level: rows}


ROW_FORMS["planning-items"] = {"parse": planningItemLevels}


## The dated current-goals notes the grooming and the daily keep in the coordinator's inbox: one row a note.
def planningGoalLevels(readKey, level, text):
    rows = []
    for line in text.splitlines():
        fields = line.split("\t")
        if len(fields) < 6 or fields[2] != "note":
            continue
        itemName = fields[1]
        if not (itemName.endswith("-daily-state-and-lock.md") or itemName.endswith("-grooming-state-and-lock.md")):
            continue
        row = newRow(itemName, itemName[:-3], "planning-item", False, fields)
        row["planning"] = {"name": itemName, "type": "current-goals", "status": "live", "done": "-",
                           "total": "-", "count": 0, "points": []}
        rows.append(row)
    return {level: rows}


ROW_FORMS["planning-goals"] = {"parse": planningGoalLevels}


## The vault's proposal items: one row a proposal.
def planningProposalLevels(readKey, level, text):
    rows = []
    for line in text.splitlines():
        fields = line.split("\t")
        if len(fields) < 10 or fields[0] != "item" or fields[6] != "proposal":
            continue
        itemName = fields[3]
        row = newRow(itemName, itemName[:-3], "planning-item", False, fields)
        row["planning"] = {"name": itemName, "type": "proposal", "status": fields[7] if fields[7] != "-" else "live",
                           "done": "-", "total": "-", "count": 0, "points": []}
        rows.append(row)
    return {level: rows}


ROW_FORMS["planning-proposals"] = {"parse": planningProposalLevels}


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

## The backlog and sketch files live in the workspace's source tree, or in the tooling origin when the workspace has no source tree.
planningSketchpadFolder = os.path.join(os.environ.get("MMDAPP", ""), "source/myx/todo-sketchpad/magic-team-scratchpad/backlog")
if not os.path.isdir(planningSketchpadFolder):
    planningSketchpadFolder = os.path.join(os.environ.get("MDLT_ORIGIN", ""), "myx/todo-sketchpad/magic-team-scratchpad/backlog")


## The planning documents under the root, Epics and sprints, and Planning documents: live only at the root and every
## one not closed under a kind's subsection. None until the typed reads answer; the epic list stays a second view.
def planningRows(state, path):
    if path and path[-1] == "goals":
        return state.rows.get(pluginLevel("planning", "goals"))
    if path and path[-1] == "backlogs":
        backlogRows = state.rows.get(pluginLevel("planning", "backlogs"))
        return None if backlogRows is None else [item for item in backlogRows if item["planning"]["type"] == "backlog" and item["planning"]["status"] != "closed"]
    if path and path[-1] == "sketches":
        sketchRows = state.rows.get(pluginLevel("planning", "sketches"))
        return None if sketchRows is None else [item for item in sketchRows if item["planning"]["type"] == "sketch" and item["planning"]["status"] != "closed"]
    if path and path[-1] == "proposals":
        proposalRows = state.rows.get(pluginLevel("planning", "proposals"))
        return None if proposalRows is None else [item for item in proposalRows if item["planning"]["status"] != "closed"]
    blueprintRows = state.rows.get(pluginLevel("planning"))
    planRows = state.rows.get(pluginLevel("planning", "plans"))
    if blueprintRows is None or planRows is None:
        return None
    rows = blueprintRows + planRows
    if path and path[-1] == "archive":
        archiveRows = list(rows)
        for archiveLeaf, archiveType in (("backlogs", "backlog"), ("sketches", "sketch"), ("proposals", "proposal")):
            archiveLevelRows = state.rows.get(pluginLevel("planning", archiveLeaf))
            if archiveLevelRows is None:
                return None
            archiveRows += [item for item in archiveLevelRows if item["planning"]["type"] == archiveType]
        return [dict(item, kind="planning-file-item") if item["planning"]["type"] in ("backlog", "sketch") else item
                for item in archiveRows if item["planning"]["status"] == "closed"]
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
        if path and path[-1] == "plans":
            lines = [looked("The vault holds no planning document.", BOLD)]
        elif path and path[-1] == "goals":
            lines = [looked("The inbox holds no current-goals note.", BOLD)]
        elif path and path[-1] == "backlogs":
            lines = [looked("The sketchpad holds no backlog file.", BOLD)]
        elif path and path[-1] == "sketches":
            lines = [looked("The sketchpad holds no sketch file.", BOLD)]
        elif path and path[-1] == "archive":
            lines = [looked("The archive holds no closed planning document.", BOLD)]
        elif path and path[-1] == "proposals":
            lines = [looked("The vault holds no proposal.", BOLD)]
        else:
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
    "rows": {"planning": (("epics", "Epics and sprints", "planning-section", True), ("plans", "Planning documents", "planning-section", True), ("goals", "Current goals", "planning-section", True), ("backlogs", "Backlogs", "planning-section", True), ("proposals", "Proposals", "planning-section", True), ("sketches", "Sketches", "planning-section", True), ("archive", "Archive", "planning-section", True))},
    "summaries": {"planning": {"lines": "planningSummary"}, "planning/epics": {"lines": "planningSummary"}, "planning/plans": {"lines": "planningSummary"}, "planning/goals": {"lines": "planningSummary"}, "planning/backlogs": {"lines": "planningSummary"}, "planning/proposals": {"lines": "planningSummary"}, "planning/sketches": {"lines": "planningSummary"}, "planning/archive": {"lines": "planningSummary"}},
    "derived": {"planning": "planningRows", "planning/epics": "planningRows", "planning/plans": "planningRows", "planning/goals": "planningRows", "planning/backlogs": "planningRows", "planning/proposals": "planningRows", "planning/sketches": "planningRows", "planning/archive": "planningRows"},
    "integrates": {"markdown": {"on": ("planning:planning-item", "planning/epics:planning-item", "planning/plans:planning-item", "planning/goals:planning-item", "planning/backlogs:planning-item", "planning/proposals:planning-item", "planning/sketches:planning-item", "planning/archive:planning-item", "planning/archive:planning-file-item")}},
    "reads": {
        ## The live list, one read for each planning type; their rows feed both this root and its epics subsection.
        "list:planning": {"operation": ["--vault-item-list", "epic-blueprint", "--with-title"], "rows": "planning-items", "kind": "planning-blueprint",
                          "also": ("list:planning/plans", "list:planning/epics", "list:@teamdata/board")},
        "list:planning/plans": {"operation": ["--vault-item-list", "planning", "--with-title"], "rows": "planning-items", "kind": "planning-plans"},
        "list:planning/epics": {"operation": ["--epic-list"], "rows": "epics", "kind": "epics",
                               "also": ("list:planning", "list:planning/plans")},
        "list:planning/goals": {"operation": ["--list-inbox-items", "--of", "magic-coordinator", "--type", "note",
                                               "--include-processed", "--grep", "state-and-lock"], "rows": "planning-goals", "kind": "planning-goals"},
        "list:planning/backlogs": {"operation": ["--planning-read", planningSketchpadFolder], "rows": "planning-items", "kind": "planning-backlogs"},
        "list:planning/sketches": {"operation": ["--planning-read", planningSketchpadFolder], "rows": "planning-items", "kind": "planning-sketches"},
        "list:planning/proposals": {"operation": ["--manager-team-data-read", "vault"], "rows": "planning-proposals", "kind": "planning-proposals"},
        "list:planning/archive": {"from": "list:planning", "also": ("list:planning/plans", "list:planning/backlogs", "list:planning/sketches", "list:planning/proposals")},
        ## One document whole for the selected row: the root and each kind's subsection have their own place.
        "view:planning:planning-item": {"operation": ["--get-vault-item", "{id}"], "once": True},
        "view:planning/epics:planning-item": {"operation": ["--get-vault-item", "{id}"], "once": True},
        "view:planning/plans:planning-item": {"operation": ["--get-vault-item", "{id}"], "once": True},
        "view:planning/goals:planning-item": {"operation": ["--manager-team-data-read", "inboxes", "magic-coordinator", "{id}"], "once": True},
        "view:planning/backlogs:planning-item": {"operation": ["--epic-read", planningSketchpadFolder + "/{id}"], "once": True},
        "view:planning/proposals:planning-item": {"operation": ["--get-vault-item", "{id}"], "once": True},
        "view:planning/sketches:planning-item": {"operation": ["--epic-read", planningSketchpadFolder + "/{id}"], "once": True},
        "view:planning/archive:planning-item": {"operation": ["--get-vault-item", "{id}"], "once": True},
        "view:planning/archive:planning-file-item": {"operation": ["--epic-read", planningSketchpadFolder + "/{id}"], "once": True},
    },
})
