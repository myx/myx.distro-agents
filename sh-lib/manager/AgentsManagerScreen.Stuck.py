##
## AgentsManagerScreen.Stuck.py -- the folder What Is Stuck of Activity: what stands still on this rig, what each cause waits for and holds up, and the way to it.
## A part of the manager screen (LocalManagerScreen.py of `myx.distro-.local`): that file executes it, in its own namespace and in the
## order of its PARTS, and it is never run by itself.
##

## Each kind of a cause, in the words of the rig portal.
STUCK_KINDS = {"question": "Question", "review": "To be accepted", "item": "Blocked work", "session": "Session that stands still", "run": "Failed run"}
FOLDER_WORDS["stuck"] = "what stands still, for how long, and what each holds up"


## What `--manager-stuck-list` printed, a row a cause, in its order.
def stuckLevels(readKey, stuckLevel, stuckText):
    stuckRows = []
    for stuckLine in stuckText.splitlines():
        stuckFields = stuckLine.split("\t")
        if len(stuckFields) >= 10:
            stuckRow = newRow(stuckFields[1], stuckFields[2], "stuck", False, stuckFields)
            stuckRow["stuck"] = dict(zip(("kind", "id", "name", "state", "since", "waits", "holds", "products", "device", "run"), stuckFields))
            stuckRow["stuck"]["sinceAt"] = float(stuckFields[4]) if stuckFields[4].isdigit() else askedEpoch({"asked-at": stuckFields[4]})
            stuckRow["tail"] = stuckFields[0]
            stuckRows.append(stuckRow)
    return {stuckLevel: stuckRows}


ROW_FORMS["stuck"] = {"parse": stuckLevels}


## The left window for the cause selected.
def stuckFocus(state, row):
    if not row.get("stuck"):
        return None
    stuckHeld = row["stuck"]
    stuckRun = stuckHeld["kind"] == "run"
    return [looked(namePart, BOLD) for namePart in wrapToCells(stuckHeld["name"], max(10, state.viewWidth - 1))] + [STUCK_KINDS.get(stuckHeld["kind"], stuckHeld["kind"])] + factLines([
        ("routine" if stuckRun else "state", absent(stuckHeld["state"])),
        ("waits for", absent(stuckHeld["waits"])),
        ("failing since" if stuckRun else "waits since", stuckHeld["since"] if stuckHeld["sinceAt"] is None else "%s (%s ago)" % (
            datetime.datetime.fromtimestamp(stuckHeld["sinceAt"]).astimezone().strftime("%Y-%m-%d %H:%M %z"), ageText(stuckHeld["sinceAt"], nowEpoch()))),
        ("holds up", "nothing" if stuckHeld["holds"] == "0" else "1 item" if stuckHeld["holds"] == "1" else stuckHeld["holds"] + " items"),
        ("products", absent(stuckHeld["products"])),
        ("session", "" if stuckHeld["device"] == stuckHeld["id"] else absent(stuckHeld["device"])),
        ("run", stuckHeld["run"]),
        ("id", stuckHeld["id"]),
    ], state.viewWidth)


## The table of those rows, as the folder and the page of a product show it.
def stuckTable(state, stuckRows):
    return tableSummaryLines(state, ("NAME", "KIND", "SINCE", "WAITS FOR", "HOLDS UP"),
                             [[held["label"], STUCK_KINDS.get(held["stuck"]["kind"], held["stuck"]["kind"]), ageText(held["stuck"]["sinceAt"], nowEpoch()) or held["stuck"]["since"],
                               absent(held["stuck"]["waits"]), held["stuck"]["holds"]] for held in stuckRows], ("key", "enum", "text", "text", "text"))


## The table of the folder, or that nothing is stuck.
def stuckSummary(state, path, row, form):
    stuckRows = listedRows(state, path)
    if stuckRows is None:
        return None
    if not stuckRows:
        return [looked("Everything moves.", BOLD)]
    return stuckTable(state, stuckRows)


## The folder stands where the rig has team data, which holds the board it reads.
def stuckShown(state, path):
    return teamDataHere(state)


## What of it needs attention, by its kind: the id, the label and the level of the need. A question counts where it is put to the person at this console.
STUCK_NEEDS = {"question": ("questions", "Questions To You", "warn"), "review": ("reviews", "To Be Accepted", "warn"), "item": ("items", "Blocked Work", "warn"),
               "session": ("sessions", "Sessions That Stand Still", "warn"), "run": ("runs", "Failed Runs", "bad")}


def stuckNeeds(state):
    if not stuckShown(state, None):
        return False
    stuckRows = state.rows.get(pluginLevel("activity", "stuck"))
    if stuckRows is None:
        return None
    stuckGiven = []
    for stuckKind, (needId, needLabel, needLevel) in STUCK_NEEDS.items():
        needRows = [held for held in stuckRows if held["stuck"]["kind"] == stuckKind and (stuckKind != "question" or held["stuck"]["waits"] == "human-owner")]
        stuckGiven.append({"id": needId, "label": needLabel, "level": needLevel, "count": len(needRows), "rows": needRows, "table": "stuckTable",
                           "since": min([held["stuck"]["sinceAt"] for held in needRows if held["stuck"]["sinceAt"]] or [0]),
                           "place": "@pending" if stuckKind == "question" else "@activity/stuck", "leaf": needRows[0]["id"] if needRows else None})
    return stuckGiven


## Enter on a cause: the screen goes to the thing itself, in the place that holds it.
def stuckOpen(state, row):
    stuckHeld = row["stuck"]
    stuckLeaf = stuckHeld["id"]
    if stuckHeld["kind"] == "question":
        stuckPlace = "@pending"
    elif stuckHeld["kind"] in ("review", "item"):
        stuckPlace = "@teamdata/board/" + stuckHeld["state"]
        stuckLeaf += ".md"
    elif any(held["id"] == stuckLeaf for held in activeSessionRows(state, None) or ()):
        stuckPlace = "@activity/active-sessions"
    else:
        stuckPlace = "@activity/closed-sessions"
        ## one that no page read so far holds is read by its id, and never looked for page by page
        if all(held["id"] != stuckLeaf for held in closedHeld(state) or ()):
            state.rows[WANTED_OF] = stuckLeaf
            state.plans.pop(WANTED_READ, None)
            state.forced.add(WANTED_READ)
    return goLink(state, {"link": stuckPlace, "leaf": stuckLeaf})


## `R` on a failed run: that run alone is started again, by the operation of the sessions.
def stuckRestart(state, row):
    stuckRun = row["stuck"]["run"]
    if "action:restart:" + stuckRun in state.asked:
        return tell(state, "Restart", "R: the restart of this run is asked for already, and its answer has not come")
    askCall(state, "restart", stuckRun, callWords("restart:run", stuckRun), None)
    return "restart asked of the tooling: the run of %s" % row["label"]


ACTION_HANDLERS["stuck-open"] = stuckOpen
ACTION_HANDLERS["stuck-restart"] = stuckRestart
ACTION_HANDLERS["stuck-member"] = lambda state, row: goLink(state, {"link": "@team", "leaf": row["stuck"]["name"]})
ACTION_FITS["stuck-open"] = lambda state, row: bool(row and row.get("stuck"))
ACTION_FITS["stuck-restart"] = ACTION_FITS["stuck-member"] = lambda state, row: bool(row and row.get("stuck") and row["stuck"]["run"])
ACTION_REFUSALS["stuck-restart"] = ACTION_REFUSALS["stuck-member"] = lambda state, row: "it is for a failed run"


## ---- the plugin: `What Is Stuck` ----

registerPlugin({
    "name": "stuck",
    "apps": ("agents",),
    "rows": {"@activity": (("stuck", "What Is Stuck", "stuck-folder", True, "stuckShown"),)},
    "summaries": {"@activity/stuck": {"lines": "stuckSummary"}},
    "focus": {"@activity/stuck": "stuckFocus"},
    ## the read goes over the whole board, so it has a long period of its own, and it is due only while the folder or the Dashboard is shown
    "reads": {"list:@activity/stuck": {"operation": ["--manager-stuck-list"], "rows": "stuck", "kind": "stuck", "period": 300, "beside": "list:@dashboard", "shown": "stuckShown"}},
    "integrates": {"dashboard": {"needs": ({"ids": tuple(needForm[0] for needForm in STUCK_NEEDS.values()), "from": "stuckNeeds"},)}},
    "commands": (
        {"name": "stuckopen", "keys": ("ENTER",), "menu": ("view", 3), "label": "~O~pen it", "status": "Open", "views": ("@activity/stuck",),
         "for": "what is stuck", "on": ("@activity/stuck:stuck",), "only": True, "enters": True, "says": "open", "does": ("action", "stuck-open")},
        {"name": "stuckrestart", "keys": ("R",), "menu": ("view", 3), "label": "Sta~r~t it again", "status": "Restart", "window": "list", "views": ("@activity/stuck",),
         "for": "a failed run", "on": ("@activity/stuck:stuck",), "does": ("action", "stuck-restart"), "calls": ("restart:run",)},
        {"name": "stuckmember", "keys": ("o",), "menu": ("view", 3), "label": "Go to the ~m~ember", "status": "Member", "window": "list", "views": ("@activity/stuck",),
         "for": "a failed run", "on": ("@activity/stuck:stuck",), "does": ("action", "stuck-member")},
    ),
})
