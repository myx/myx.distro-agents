##
## AgentsManagerScreen.TeamData.py -- the root Team Data of the manager screen: its board, its audit and its vault, its figures and its cleanups. A part of the screen (LocalManagerScreen.py of `myx.distro-.local`), executed by that file in its own namespace in the order of its PARTS; never run by itself.
##

## What `--manager-team-data-read <store>` printed: the rows of its folders (each with how many items it holds) and its items, and the store itself, whether it is there and how much it holds.
def parseStoreRows(storeText):
    storeRows = []
    storeHeld = []
    for storeLine in storeText.splitlines():
        storeFields = storeLine.split("\t")
        if storeFields[0] == "store" and len(storeFields) >= 5:
            storeHeld = [{"state": storeFields[2], "folders": storeFields[3], "items": storeFields[4]}]
        elif storeFields[0] == "folder" and len(storeFields) >= 4:
            storeRow = newRow(storeFields[2], storeFields[2], "folder", True, storeFields)
            storeRow["tail"] = storeFields[3]
            storeRow["folder"] = {"items": storeFields[3]}
            storeRows.append(storeRow)
    return storeRows + parseItemRows(storeText), storeHeld


## The `item` rows of a read of the team data, each by its name with its size at the end of its line, and what the read gives of its front matter (type, status, owner, date).
def parseItemRows(itemText):
    itemRows = []
    for itemLine in itemText.splitlines():
        itemFields = itemLine.split("\t")
        if itemFields[0] == "item" and len(itemFields) >= 6:
            itemRow = newRow(itemFields[3], itemFields[3], "item", False, itemFields)
            itemRow["item"] = {"name": itemFields[3], "bytes": itemFields[4], "stamp": itemFields[5]}
            itemRow["item"].update((frontName, unspaced(frontValue)) for frontName, frontValue in zip(ITEM_FRONT, itemFields[6:10]))
            itemRow["tail"] = shortBytes(itemFields[4])
            itemRows.append(itemRow)
    return itemRows


## The summary of a store: whether it is there, its folders with how many items each holds, and how many items lie in it itself; plainly where it holds none.
def storeSummary(summaryState, summaryPath, summaryRow, summaryForm):
    summaryStore = summaryState.rows.get(STORE_OF + levelKey(summaryPath))
    summaryRows = summaryState.rows.get(levelKey(summaryPath))
    if not summaryStore or summaryRows is None:
        return None
    summaryStore = summaryStore[0]
    if summaryStore["state"] != "present":
        return ["%s: there is none in this team data: it has no such folder." % summaryRow["label"]]
    summaryFolders = [summaryHeld for summaryHeld in summaryRows if summaryHeld["kind"] == "folder"]
    summaryItems = [summaryHeld for summaryHeld in summaryRows if summaryHeld["kind"] == "item"]
    if not summaryFolders and not summaryItems:
        return ["%s: empty. It holds no items." % summaryRow["label"]]
    return tableSummaryLines(summaryState, ("FOLDER", "ITEMS"), [[summaryHeld["label"], summaryHeld["folder"]["items"]] for summaryHeld in summaryFolders]
                             + [[summaryHeld["label"], "-"] for summaryHeld in summaryItems], ("key", "text"))


## What the read of a folder gives of each item's front matter, in its order after the stamp.
ITEM_FRONT = ("type", "status", "owner", "date")
## The columns of the table of a folder's items: its name, its front matter, its date (or the stamp of its name), its size; a column no item has a word for is left out.
ITEM_COLUMNS = (
    ("NAME", lambda columnItem: columnItem["name"], "key"),
    ("TYPE", lambda columnItem: columnItem.get("type", ""), "enum"),
    ("DATE", lambda columnItem: columnItem.get("date", "")[:16] or stampText(columnItem["stamp"]), "text"),
    ("OWNER", lambda columnItem: columnItem.get("owner", ""), "text"),
    ("STATUS", lambda columnItem: columnItem.get("status", ""), "enum"),
    ("SIZE", lambda columnItem: shortBytes(columnItem["bytes"]), "text"),
)
## The Board's columns leave out the type and the size, and its date is the front matter's alone.
STORE_ITEM_COLUMNS = {"board": tuple(("DATE", lambda columnItem: columnItem.get("date", "")[:16], "text") if columnEntry[0] == "DATE" else columnEntry
                                     for columnEntry in ITEM_COLUMNS if columnEntry[0] not in ("TYPE", "SIZE"))}


## The stamp of an item's name, `<YYYYMMDD>T<HHMM>`, as a date: `2026-10-01 09:00`.
def stampText(stampName):
    if len(stampName) != 13 or not (stampName[:8] + stampName[9:]).isdigit():
        return ""
    return "%s-%s-%s %s:%s" % (stampName[:4], stampName[4:6], stampName[6:8], stampName[9:11], stampName[11:])


## The summary of a folder of a store: its items as a table (tableSummaryLines), the newest first where their names are dated, in the store's own columns where it has them (STORE_ITEM_COLUMNS).
def itemsSummary(itemsState, itemsPath, itemsRow, itemsForm):
    itemsRows = itemsState.rows.get(levelKey(itemsPath))
    if itemsRows is None:
        return None
    itemsList = [itemsHeld for itemsHeld in itemsRows if itemsHeld.get("item")]
    if not itemsList:
        return ["%s: empty. It holds no items." % itemsRow["label"]]
    itemsColumns = [itemsColumn for itemsColumn in STORE_ITEM_COLUMNS.get(itemsForm.get("store"), ITEM_COLUMNS) if any(itemsColumn[1](itemsHeld["item"]) for itemsHeld in itemsList)]
    return tableSummaryLines(itemsState, [itemsColumn[0] for itemsColumn in itemsColumns], [[itemsColumn[1](itemsHeld["item"]) or "-" for itemsColumn in itemsColumns] for itemsHeld in itemsList],
                             [itemsColumn[2] for itemsColumn in itemsColumns])


## Why a path is not there now, in words: the "says" of the first step of it that stands only where what it shows is there (SECTIONS_WHEN); "" where it is there.
def pathHidden(hiddenState, hiddenPath):
    for hiddenIndex in range(1, len(hiddenPath) + 1):
        hiddenWhen = SECTIONS_WHEN.get("/".join(hiddenPath[:hiddenIndex]))
        if hiddenWhen is not None and not globals()[hiddenWhen["shown"]](hiddenState):
            return hiddenWhen["says"]
    return ""


## Which roots stand in the list now, for the number keys (SECTIONS_NOW, goKeys): at every turn.
def noteRoots(rootsState):
    SECTIONS_NOW[:] = [sectionId for sectionId, sectionLabel in SECTIONS if SECTIONS_WHEN.get(sectionId) is None or globals()[SECTIONS_WHEN[sectionId]["shown"]](rootsState)]


## The figures of a block of `Team Data` by their keys, as the dashboard last gave them.
def teamDataFigures(figuresState, blockId):
    for figuresRow in pluginRows(figuresState, "teamdata"):
        if figuresRow["id"] == blockId and figuresRow.get("block"):
            return [(figuresFigure["key"], figuresFigure) for figuresFigure in figuresRow["block"]["figures"]]
    return None


## The level of the read that decides whether the root stands in the list at all (TEAM_DATA_READS), and what it printed as rows: the one block of the team data of the dashboard, alone, so that it never replaces the blocks of the root's own read.
TEAM_DATA_HERE = "here"


def parseTeamDataHere(readKey, hereLevel, hereText):
    return {hereLevel: parseBlockRows(hereText)}


ROW_FORMS["team-data-here"] = {"parse": parseTeamDataHere}


## Team data is configured for this workspace: a team rig whose root is set and there, as the dashboard read says, re-read at the start and whenever something may have changed it (readNow); before that read answers, or where the tooling gives no mode, the root's own read decides.
def teamDataHere(hereState):
    blockId, figureKey, hereValue = TEAM_DATA["present"]
    hereRows = hereState.rows.get(pluginLevel("teamdata", TEAM_DATA_HERE))
    if hereRows is None:
        hereRows = pluginRows(hereState, "teamdata")
    hereFigures = dict((hereFigure["key"], hereFigure["value"]) for hereRow in hereRows if hereRow["id"] == blockId and hereRow.get("block") for hereFigure in hereRow["block"]["figures"])
    return hereFigures.get(figureKey) == hereValue and hereFigures.get("mode") in (None, TEAM_DATA["teamRig"])


## A line of the digest of the settings, as it was last read: by its subject, its group (None: any) and its key; None where it was not read or holds no such line.
def digestLineOf(digestState, digestSubject, digestGroup, digestKey):
    for digestRoot in ("configuration", "settings"):
        for digestRow in pluginRows(digestState, digestRoot, digestSubject):
            digestLine = digestRow.get("line")
            if digestLine and digestLine["key"] == digestKey and digestGroup in (None, digestLine["group"]):
                return digestLine
    return None


## The mode of the workspace, as what it shows as and where it comes from; None where the digest was not read.
def modeShown(modeState):
    modeLine = digestLineOf(modeState, *TEAM_DATA["mode"])
    if modeLine is None:
        return None
    modeLabel = dict(modeLine["choices"]).get(modeLine["value"]) or modeLine["value"]
    return modeLabel, SOURCE_WORDS.get(modeLine["source"], modeLine["source"])


## A figure for the eye: its value short by its unit, and the level of a figure that has one beyond the first, in words.
def figureShown(shownFigure):
    shownOrder = [shownName for shownName, shownLevel in DASHBOARD["levels"]]
    shownWorse = shownFigure["level"] in shownOrder and shownOrder.index(shownFigure["level"]) > 0
    return figureValue(shownFigure) + ("  (%s)" % shownFigure["level"] if shownWorse else "")


## The summary of `Team Data`: as its caption whether it is there and its size; as facts the mode, the remote and the branch; its other figures, its git state (gitLines), its board and its main loop, each as a table in the look of its level (the main loop judged on a full team rig alone), from the blocks the dashboard gave and the digest of the settings, each where it was read.
def teamDataSummary(teamState, teamPath, teamRow, teamForm):
    teamData = teamDataFigures(teamState, TEAM_DATA["data"])
    if teamData is None:
        return None
    teamFigures = dict(teamData)
    teamRoot = teamFigures.get(TEAM_DATA["root"])
    teamSize = [figureValue(teamFigure) for teamKey, teamFigure in teamData if teamFigure["unit"] == "bytes"]
    teamLines = [looked("Team data: %s%s." % ("there" if teamDataHere(teamState) else "not there", ", " + teamSize[0] if teamSize else ""), BOLD)]
    teamMode = modeShown(teamState)
    teamFull = digestLineOf(teamState, *TEAM_DATA["full"])
    teamFull = teamFull is not None and teamFull["state"] == "set"
    teamRemote = digestLineOf(teamState, *TEAM_DATA["remote"])
    teamBranch = digestLineOf(teamState, *TEAM_DATA["branch"])
    ## the root by the rule of the locations where the view takes it, so it is broken to the pane as it shows
    teamPairs = [("root", (placedLine(teamState, teamRoot["value"])[0] if placedShown(teamState) else teamRoot["value"]) if teamRoot else "none is configured",
              None if teamRoot else LEVEL_WARN)]
    if teamMode is None:
        teamPairs.append(("mode", "being read", DIM))
    else:
        teamPairs.extend([
            ("mode", "%s, %s%s" % (teamMode[0], teamMode[1], "; a full team rig" if teamFull else "")),
            ("remote", teamRemote["value"] if teamRemote and teamRemote["state"] == "set" else "none: no shared persistence is set"),
            ("branch", teamBranch["value"] if teamBranch and teamBranch["state"] == "set" else "not set: the tooling's own")])
    teamLines.extend(factLines(teamPairs, teamState.viewWidth))
    teamModeLine = digestLineOf(teamState, *TEAM_DATA["mode"])
    if teamModeLine is not None and teamModeLine["value"] == TEAM_DATA["justAgents"]:
        ## in the mode Just Agents there is no board and no team data, and the pane says so
        teamLines.extend(["", looked("Team data is not available in this mode: a workspace that is just agents has no board and no team data.", LEVEL_WARN)])
    teamOther = [teamFigure for teamKey, teamFigure in teamData if teamKey not in (TEAM_DATA["root"], TEAM_DATA["present"][1])
             and teamFigure["unit"] != "bytes" and not teamKey.startswith(TEAM_DATA["board"])]
    if teamOther:
        teamHead, teamBlocks = paneTable(("FIGURE", "VALUE"), [[unspaced(teamFigure["label"]), figureShown(teamFigure)] for teamFigure in teamOther],
                                 max(10, teamState.viewWidth - 1), wrap=teamState.wrap, indent="  ", looks=[[None, dict(DASHBOARD["levels"]).get(teamFigure["level"], {}).get("look")] for teamFigure in teamOther])
        teamLines.extend(headingLines("Items") + teamHead + [teamLine for teamBlock in teamBlocks for teamLine in teamBlock])
    teamGit = teamDataFigures(teamState, TEAM_DATA["git"])
    if teamGit:
        teamLines.extend(headingLines("Git") + gitLines(dict(teamGit), teamState.viewWidth))
    teamBoard = [(teamKey[len(TEAM_DATA["board"]):], teamFigure) for teamKey, teamFigure in teamData if teamKey.startswith(TEAM_DATA["board"])]
    if teamBoard:
        teamLines.extend(headingLines("Board") + summaryTable(("STATE", "ITEMS"), [[teamName, figureValue(teamFigure)] for teamName, teamFigure in teamBoard], teamState.viewWidth))
    teamLoop = teamDataFigures(teamState, TEAM_DATA["loop"])
    if teamLoop:
        teamLines.extend(headingLines("Main loop" + ("" if teamFull else " (not judged here: a full team rig alone is)")))
        teamHead, teamBlocks = paneTable(("FIGURE", "VALUE"), [[unspaced(teamFigure["label"]), figureShown(teamFigure)] for teamKey, teamFigure in teamLoop],
                                 max(10, teamState.viewWidth - 1), wrap=teamState.wrap, indent="  ",
                                 looks=[[None, dict(DASHBOARD["levels"]).get(teamFigure["level"], {}).get("look") if teamFull else None] for teamKey, teamFigure in teamLoop])
        teamLines.extend(teamHead + [teamLine for teamBlock in teamBlocks for teamLine in teamBlock])
    else:
        teamLines.extend(["", looked("No main loop here: a workspace has one in the mode %s alone." % TEAM_DATA["teamRig"], DIM)])
    return teamLines


## The git state of the team data, as its block gives it, as facts: its branch and what it tracks, ahead and behind as of its last fetch, what is not committed, each in the look of its level, and its last commit.
def gitLines(gitFigures, gitWidth):
    gitText = dict((figureKey, unspaced(gitFigures[figureKey]["value"])) for figureKey in ("repository", "branch", "upstream", "ahead", "behind", "uncommitted", "last-subject") if figureKey in gitFigures)
    if gitText.get("repository", "") != "yes":
        return factLines([("repository", "none: the team data is no repository")], gitWidth)
    return factLines([
        ("branch", "%s, %s" % (gitText.get("branch", "") or "no branch", ("tracking " + gitText["upstream"]) if gitText.get("upstream", "") else "tracking nothing")),
        ("ahead", gitText.get("ahead", ""), dict(DASHBOARD["levels"]).get(gitFigures["ahead"]["level"], {}).get("look") if "ahead" in gitFigures else None),
        ("behind", gitText.get("behind", ""), dict(DASHBOARD["levels"]).get(gitFigures["behind"]["level"], {}).get("look") if "behind" in gitFigures else None),
        ("uncommitted", gitText.get("uncommitted", ""), dict(DASHBOARD["levels"]).get(gitFigures["uncommitted"]["level"], {}).get("look") if "uncommitted" in gitFigures else None),
        ("last commit", "%s ago%s" % (figureValue(gitFigures["last-commit"]), (": " + gitText["last-subject"]) if gitText.get("last-subject", "") else "") if "last-commit" in gitFigures else ""),
    ], gitWidth)


## Why a cleanup is not offered here, or nothing: one that needs a rig, in any mode of the workspace but a team rig, by the label of that mode; and while the mode is read.
def cleanupRefusal(refusalState, refusalRow):
    refusalCleanup = (dict(CLEANUPS).get(refusalRow["id"]) if refusalRow is not None and refusalRow["kind"] == "operation" else None)
    if refusalCleanup is not None and refusalCleanup["needs"] == "remote":
        refusalRemote = digestLineOf(refusalState, *TEAM_DATA["remote"])
        if digestLineOf(refusalState, *TEAM_DATA["mode"]) is None:
            return "whether a git remote of the team data is set is still being read"
        return "" if refusalRemote is not None and refusalRemote["state"] == "set" else "no git remote of the team data is set"
    if refusalCleanup is None or refusalCleanup["needs"] != "rig":
        return ""
    refusalLine = digestLineOf(refusalState, *TEAM_DATA["mode"])
    if refusalLine is None:
        return "whether this workspace is a team rig is still being read"
    if refusalLine["value"] != TEAM_DATA["teamRig"]:
        return "for a team rig alone: this workspace is %s" % modeShown(refusalState)[0]
    return ""


## What the left window shows of a cleanup: what it does, the operation it runs, what it needs, and whether it is offered here, in the look of what is well or what to look at.
def cleanupLines(linesState, linesRow):
    linesCleanup = (dict(CLEANUPS).get(linesRow["id"]) if linesRow is not None and linesRow["kind"] == "operation" else None)
    linesRefusal = cleanupRefusal(linesState, linesRow)
    linesText = wrapToCells(linesCleanup["does"], max(10, linesState.viewWidth - 1)) + [""]
    linesText.extend(factLines([("runs", commandText(linesCleanup["operation"])),
                            ("needs", {"rig": "a team rig", "remote": "a git remote of the team data"}.get(linesCleanup["needs"], "nothing more")),
                            ("here", ("not offered: " + linesRefusal) if linesRefusal else "offered", LEVEL_WARN if linesRefusal else LEVEL_OK)], linesState.viewWidth))
    return linesText


## The summary of `Operations`: how many there are and how many run here as its caption, then each as a row: whether it runs here, in its look, and why not.
def cleanupsSummary(cleanupsState, cleanupsPath, cleanupsRow, cleanupsForm):
    cleanupsRows = [newRow(cleanupId, cleanupsEntry["label"], "operation") for cleanupId, cleanupsEntry in CLEANUPS]
    cleanupsRefusals = [cleanupRefusal(cleanupsState, cleanupsHeld) for cleanupsHeld in cleanupsRows]
    tableCount(cleanupsState, cleanupsRows)
    cleanupsHead, cleanupsBlocks = paneTable(("OPERATION", "HERE", "WHY NOT"), [
        [cleanupsHeld["label"], "not here" if cleanupsRefusal else "runs here", cleanupsRefusal or "-"] for cleanupsHeld, cleanupsRefusal in zip(cleanupsRows, cleanupsRefusals)],
        max(10, cleanupsState.viewWidth - 1), wrap=cleanupsState.wrap, kinds=("key", "enum", "text"), indent="  ",
        looks=[[None, LEVEL_WARN if cleanupsRefusal else LEVEL_OK, None] for cleanupsRefusal in cleanupsRefusals])
    return cleanupsHead + [cleanupsLine for cleanupsBlock in cleanupsBlocks for cleanupsLine in cleanupsBlock]


def askCleanup(askState, askRow):
    askEntry = (dict(CLEANUPS).get(askRow["id"]) if askRow is not None and askRow["kind"] == "operation" else None)
    if askEntry is None:
        return ""
    openDialog(askState, "cleanup", {"about": {"lines": [
        ("runs", askRow["label"]), ("operation", commandText(askEntry["operation"])), askEntry["does"],
        "It runs at once and unattended, in a window that follows what it writes. Run starts it; Cancel and Esc do nothing."]}},
        about={"id": askRow["id"], "label": askRow["label"]}, title="Run: %s" % askRow["label"])
    return ""


ACTION_HANDLERS["cleanup"] = askCleanup
ACTION_FITS["cleanup"] = lambda fitState, fitRow: (dict(CLEANUPS).get(fitRow["id"]) if fitRow is not None and fitRow["kind"] == "operation" else None) is not None and not cleanupRefusal(fitState, fitRow)
ACTION_REFUSALS["cleanup"] = cleanupRefusal


def submitCleanup(submitState, submitDialog, submitButton):
    closeDialog(submitState)
    runFollowed(submitState, submitDialog["about"]["label"], dict(CLEANUPS)[submitDialog["about"]["id"]]["operation"])
    return None


DIALOG_HANDLERS["cleanup"] = submitCleanup


## What the left pane shows of the operation selected among the cleanups of the team data.
def cleanupsFocus(focusState, focusRow):
    return cleanupLines(focusState, focusRow) if focusRow["kind"] == "operation" else None


## The root `Team Data`: its own blocks of the dashboard, its git state among them, read only while the root is selected or opened (TEAM_DATA), and the digest of the settings read beside them ("also") for the mode and the remote; its `Operations` reads the digest.
TEAM_DATA_READS = {
    ## whether the root stands in the list: the block of the team data of the dashboard, read at the start and asked again whenever anything may have changed it ("recheck", readNow)
    "list:teamdata/" + TEAM_DATA_HERE: {"operation": ["--manager-dashboard-read", "team-data"], "rows": "team-data-here", "kind": "here", "always": True, "seldom": True, "recheck": True},
    "list:teamdata": {"operation": ["--manager-dashboard-read", "team-data", "team-data-git", "loop"], "rows": "blocks", "also": ("list:@settings",)},
    "list:teamdata/operations": {"from": "list:@settings"},
}
TEAM_DATA_SUMMARIES = {
    "teamdata": {"lines": "teamDataSummary"},
    "teamdata/operations": {"lines": "cleanupsSummary"},
    "teamdata/board": {"lines": "storeSummary"},
    "teamdata/audit": {"lines": "storeSummary"},
    "teamdata/vault": {"lines": "storeSummary"},
}
## The stores of the team data (TEAM_DATA_STORES): a store, its folders and the items in it; a folder of it, its items; and one item whole, its text, read once it is selected.
for storeId, storeLabel in TEAM_DATA_STORES:
    TEAM_DATA_READS.update({
        "list:teamdata/%s" % storeId: {"operation": ["--manager-team-data-read", storeId], "rows": "data-store"},
        "list:teamdata/%s/*" % storeId: {"operation": ["--manager-team-data-read", storeId, "{level}"], "rows": "data-items"},
        "view:teamdata/%s:item" % storeId: {"operation": ["--manager-team-data-read", storeId, "-", "{id}"], "once": True},
        "view:teamdata/%s/*:item" % storeId: {"operation": ["--manager-team-data-read", storeId, "{level}", "{id}"], "once": True},
    })
    TEAM_DATA_SUMMARIES["teamdata/%s/*" % storeId] = {"lines": "itemsSummary", "store": storeId}

registerPlugin({
    "name": "teamdata",
    "apps": ("agents",),
    "mount": "magic-team",
    "root": {"id": "teamdata", "label": "Team Data", "go": "Tea~m~ Data", "group": "team",
             "when": {"shown": "teamDataHere", "says": "no team data is configured for this workspace"}},
    "rows": {
        "teamdata": (("operations", "Operations", "operations", True),) + tuple((storeId, entryLabel, "store", True) for storeId, entryLabel in TEAM_DATA_STORES),
        "teamdata/operations": tuple((cleanupId, cleanupEntry["label"], "operation", False) for cleanupId, cleanupEntry in CLEANUPS),
    },
    "focus": {"teamdata": "dashboardFocus", "teamdata/operations": "cleanupsFocus"},
    "summaries": TEAM_DATA_SUMMARIES,
    "reads": TEAM_DATA_READS,
    "commands": (
        {"name": "cleanup", "keys": ("ENTER",), "menu": ("view", 3), "label": "Run the ~o~peration", "status": "Run",
         "views": ("teamdata/operations",), "for": "an operation of the team data", "on": ("teamdata/operations:operation",), "only": True, "says": "run", "does": ("action", "cleanup")},
    ),
    "integrates": {
        "markdown": {
            "on": tuple(placeKey for storeId, storeLabel in TEAM_DATA_STORES for placeKey in ("teamdata/%s:item" % storeId, "teamdata/%s/*:item" % storeId)),
        },
    },
})


## The levels of the `data-items` read: registered with the list, so the list asks the form rather than naming this parser.
def dataItemsLevels(readKey, itemsLevel, itemsText):
    return {itemsLevel: parseItemRows(itemsText)}


ROW_FORMS["data-items"] = {"parse": dataItemsLevels}


## The levels of the `blocks` read, registered with the list; the blocks the root `Team Data` holds come with the same read, so this row carries them.
def blocksLevels(readKey, blocksLevel, blocksText):
    blocksRows = parseBlockRows(blocksText)
    blocksMap = {blocksLevel: blocksRows}
    if blocksLevel != pluginLevel("teamdata"):
        blocksMap[pluginLevel("teamdata")] = [dict(blocksRow) for blocksRow in blocksRows if blocksRow["id"] in TEAM_DATA["blocks"]]
    return blocksMap


ROW_FORMS["blocks"] = {"parse": blocksLevels}


## The levels of the `data-store` read: its rows, and the store it names beside them.
def dataStoreLevels(readKey, storeLevel, storeText):
    storeRows, storeHeld = parseStoreRows(storeText)
    return {storeLevel: storeRows, STORE_OF + storeLevel: storeHeld}


ROW_FORMS["data-store"] = {"parse": dataStoreLevels}
