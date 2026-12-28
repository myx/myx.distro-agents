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
        if len(stuckFields) >= 9:
            stuckRow = newRow(stuckFields[1], stuckFields[2], "stuck", False, stuckFields)
            stuckRow["stuck"] = dict(zip(("kind", "id", "name", "state", "since", "waits", "holds", "products", "device"), stuckFields))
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
        ("failed at" if stuckRun else "waits since", stuckHeld["since"] if stuckHeld["sinceAt"] is None else "%s (%s ago)" % (
            datetime.datetime.fromtimestamp(stuckHeld["sinceAt"]).astimezone().strftime("%Y-%m-%d %H:%M %z"), ageText(stuckHeld["sinceAt"], nowEpoch()))),
        ("holds up", "nothing" if stuckHeld["holds"] == "0" else "1 item" if stuckHeld["holds"] == "1" else stuckHeld["holds"] + " items"),
        ("products", absent(stuckHeld["products"])),
        ("session", "" if stuckHeld["device"] == stuckHeld["id"] else absent(stuckHeld["device"])),
        ("id", stuckHeld["id"]),
    ], state.viewWidth)


## The table of the folder, or that nothing is stuck.
def stuckSummary(state, path, row, form):
    stuckRows = listedRows(state, path)
    if stuckRows is None:
        return None
    if not stuckRows:
        return [looked("Everything moves.", BOLD)]
    return tableSummaryLines(state, ("NAME", "KIND", "SINCE", "WAITS FOR", "HOLDS UP"),
                             [[held["label"], STUCK_KINDS.get(held["stuck"]["kind"], held["stuck"]["kind"]), ageText(held["stuck"]["sinceAt"], nowEpoch()) or held["stuck"]["since"],
                               absent(held["stuck"]["waits"]), held["stuck"]["holds"]] for held in stuckRows], ("key", "enum", "text", "text", "text"))


## The folder stands where the rig has team data, which holds the board it reads.
def stuckShown(state, path):
    return teamDataHere(state)


## Enter on a cause: the screen goes to the thing itself, onto its row, in the place that holds it.
def stuckOpen(state, row):
    stuckHeld = row["stuck"]
    stuckLeaf = stuckHeld["id"]
    if stuckHeld["kind"] == "question":
        stuckPlace = "@pending"
    elif stuckHeld["kind"] in ("review", "item"):
        stuckPlace = "@teamdata/board/" + stuckHeld["state"]
        stuckLeaf += ".md"
    else:
        stuckPlace = "@activity/" + ("active-sessions" if any(held["id"] == stuckLeaf for held in activeSessionRows(state, None) or ()) else "closed-sessions")
    stuckRefused = goLink(state, {"link": stuckPlace})
    if not stuckRefused:
        state.cursors.setdefault(levelKey(state.goTo), {"key": None, "index": 0, "top": 0})["want"] = stuckLeaf
    return stuckRefused


ACTION_HANDLERS["stuck-open"] = stuckOpen
ACTION_FITS["stuck-open"] = lambda state, row: bool(row and row.get("stuck"))


## ---- the plugin: `What Is Stuck` ----

registerPlugin({
    "name": "stuck",
    "apps": ("agents",),
    "rows": {"@activity": (("stuck", "What Is Stuck", "stuck-folder", True, "stuckShown"),)},
    "summaries": {"@activity/stuck": {"lines": "stuckSummary"}},
    "focus": {"@activity/stuck": "stuckFocus"},
    ## the read goes over the whole board, so it has a long period of its own, and it is due only while the folder is shown
    "reads": {"list:@activity/stuck": {"operation": ["--manager-stuck-list"], "rows": "stuck", "kind": "stuck", "period": 300}},
    "commands": (
        {"name": "stuckopen", "keys": ("ENTER",), "menu": ("view", 3), "label": "~O~pen it", "status": "Open", "views": ("@activity/stuck",),
         "for": "what is stuck", "on": ("@activity/stuck:stuck",), "only": True, "enters": True, "says": "open", "does": ("action", "stuck-open")},
    ),
})
