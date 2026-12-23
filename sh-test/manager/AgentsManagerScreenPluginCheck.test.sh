#!/usr/bin/env bash
## Behavioural check on the plugin mechanism of the console app, run rather than read: the screen's own code (sh-lib/manager/LocalManagerScreen.py) runs through the stand-in terminal of the driver (check-fixtures/manager-screen.driver.py), the rows put in the state as a read would put them, and a stand-in app feature registers itself the way every real one does.
## Held: a plugin's own root item, sub-items and summary; the menu and the status line following the selection; the registries of other features; level paths under a mount; buttons working from either window; the views keeping their keys; every app feature of the screen being such a plugin. Offline: no operation of the real tooling is called.
set -u
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigPackage="$MDLT_ORIGIN/myx/myx.distro-agents"
rigScreen="$MDLT_ORIGIN/myx/myx.distro-.local/sh-lib/manager/LocalManagerScreen.py"
rigFixtures="$rigPackage/sh-test/check-fixtures"
rigDriver="$rigFixtures/manager-screen.driver.py"
rigRefuse(){
	echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1
}
[ -f "$rigScreen" ] || rigRefuse "the screen is not at the origin: $rigScreen"
[ -f "$rigDriver" ] || rigRefuse "the driver of the screen tests is missing: $rigDriver"
command -v python3 > /dev/null 2>&1 || rigRefuse "no python3 on PATH"
. "$rigFixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsManagerScreenPluginCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
trap 'rm -rf -- "$rigTmp"' EXIT
export TZ=UTC

rigPassCount=0
rigFailCount=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then
		printf '  PASS  %s\n' "$1" ; rigPassCount=$(( rigPassCount + 1 ))
	else
		printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFailCount=$(( rigFailCount + 1 ))
	fi
}

cat > "$rigTmp/probe.py" <<'RIGPROBE'
import importlib.util, sys, os

screenFile, driverFile, packageRoot = sys.argv[1:4]
loadSpec = importlib.util.spec_from_file_location("rigdriver", driverFile)
screenDriver = importlib.util.module_from_spec(loadSpec)
loadSpec.loader.exec_module(screenDriver)
screenModule = screenDriver.loadScreen(screenFile)

## A stand-in plugin: the apps it keeps are the ones this run is, so the refusal of a plugin that names none is left to the one call that asks for it (noapps).
def registerPlugin(pluginItem):
    pluginItem.setdefault("apps", ("agents",))
    screenModule.registerPlugin(pluginItem)


def sayValue(itemName, saidValue):
    print("%s=%s" % (itemName, saidValue))


def attemptStep(itemName, stepFunction):
    try:
        stepFunction()
    except Exception as stepFailure:
        sayValue(itemName + ".error", "%s: %s" % (type(stepFailure).__name__, str(stepFailure)[:160].replace("\n", " ")))


def openSession(columnCount=120, lineCount=30):
    viewState = screenModule.ManagerState("")
    textSurface = screenDriver.TextSurface(columnCount, lineCount)

    def turnKeys(*pressKeys):
        for itemKey in pressKeys or (None,):
            screenModule.screenTurn(textSurface, viewState, None, 0.0, itemKey)

    def statusLine():
        return "".join(textSurface.cells[textSurface.lines - 1]).rstrip()
    return viewState, textSurface, turnKeys, statusLine


def selectRoot(viewState, rootId):
    rowList = screenModule.levelRowsAt(viewState, [])
    viewState.path = []
    viewState.cursors[""] = {"key": "section:" + rootId, "index": [rowItem["id"] for rowItem in rowList].index(rootId), "top": 0}


def selectRow(viewState, levelPath, rowId):
    viewState.path = list(levelPath)
    rowList = screenModule.levelRows(viewState)
    rowIndex = [rowItem["id"] for rowItem in rowList].index(rowId)
    viewState.cursors[screenModule.levelKey(levelPath)] = {"key": screenModule.rowKey(rowList[rowIndex]), "index": rowIndex, "top": 0}


def commandNames():
    return [commandItem["name"] for commandItem in screenModule.COMMANDS]


## ---- 9. the roots are plugins, declared by their own parts
def checkParts():
    nameList = [pluginItem["name"] for pluginItem in screenModule.PLUGIN_RECORDS]
    sayValue("ten", " ".join(itemName for itemName in ("dashboard", "pending", "magic-team", "activity", "launch", "team", "teamdata", "places", "consoles", "settings", "configuration", "manuals") if itemName in nameList))
    sayValue("sections", " ".join(sectionId for sectionId, sectionLabel in screenModule.SECTIONS))
    ownedParts = {"dashboard": "Dashboard", "activity": "Sessions", "launch": "Launch", "pending": "Pending", "magic-team": "MagicTeam", "team": "Members", "teamdata": "TeamData", "places": "Places",
             "consoles": "Consoles", "settings": "Settings", "configuration": "Configuration", "manuals": "Manuals"}
    registeredPaths = []
    for itemName, partName in sorted(ownedParts.items()):
        ## the Dashboard and the locations are the local tools': their parts stand in their package beside this one
        partFile = os.path.join(packageRoot, "..", "myx.distro-.local", "sh-lib", "manager", "LocalManagerScreen.%s.py" % partName) if itemName in ("dashboard", "places", "settings", "pending", "consoles") else os.path.join(packageRoot, "sh-lib", "manager", "AgentsManagerScreen.%s.py" % partName)
        partText = open(partFile, encoding="utf-8").read()
        registeredPaths.append("%s:%s" % (itemName, partText.count('"name": "%s"' % itemName) == 1 and "registerPlugin(" in partText))
    sayValue("ownParts", " ".join(registeredPaths))
    rootsText = open(os.path.join(packageRoot, "..", "myx.distro-.local", "sh-lib", "manager", "LocalManagerScreen.Roots.py"), encoding="utf-8").read()
    windowsText = open(os.path.join(packageRoot, "..", "myx.distro-.local", "sh-lib", "manager", "LocalManagerScreen.Windows.py"), encoding="utf-8").read()
    sayValue("noTables", " ".join(tableWord for tableWord in ("SECTIONS = (", "FIXED_ROWS = {", "SUMMARIES = {", "READS = {", "MARKDOWN_ON = (", "MARKDOWN_HELP = (", "GO_MORE = (")
                              if tableWord in rootsText or tableWord in windowsText) or "none")


attemptStep("parts", checkParts)

## ---- 8 (the screen as it is). the views keep their keys
attemptStep("clashBefore", lambda: sayValue("clashBefore", "|".join(screenModule.keyClashes()) or "none"))

## ---- the stand-in app feature
screenModule.rigSummary = lambda viewState, levelPath, rowItem, formItem: ["rig summary of %s" % rowItem["label"]]
screenModule.ACTION_HANDLERS["rigzed"] = lambda viewState, rowItem: "zed on %s" % (rowItem["id"] if rowItem else "nothing")
screenModule.ACTION_HANDLERS["rigentered"] = lambda viewState, rowItem: "entered %s" % (rowItem["id"] if rowItem else "nothing")
RIG_FEATURE = {
    "name": "rigfeature",
    "root": {"id": "rigroot", "label": "Rig Root", "go": "Rig ~R~oot", "group": "team"},
    "rows": {"rigroot": (("alpha", "Alpha Folder", "rigfolder", True),), "rigroot/alpha": (("beta", "Beta Item", "rigitem", False),)},
    "summaries": {"rigroot": {"lines": "rigSummary"}},
    "reads": {"list:rigroot": {"operation": ["--rig-list"], "rows": "records"}},
    "commands": ({"name": "rigzed", "keys": ("z",), "menu": ("question", 3), "label": "~Z~ed the rig", "status": "Zed",
                  "views": ("rigroot/alpha",), "for": "a rig item", "on": ("rigroot/alpha:rigitem",), "does": ("action", "rigzed")},),
    "integrates": {"markdown": {"on": ("rigroot/alpha:rigitem",)}},
}


def registerRig():
    registerPlugin(RIG_FEATURE)
    sayValue("registered", "yes")


attemptStep("register", registerRig)


## ---- 1, 2, 3. the root, its sub-items, its summary
def rootAndRows():
    viewState, textSurface, turnKeys, statusLine = openSession()
    sayValue("rootRow", "yes" if "rigroot" in [rowItem["id"] for rowItem in screenModule.levelRowsAt(viewState, [])] else "no")
    sayValue("rootLabel", [rowItem["label"] for rowItem in screenModule.levelRowsAt(viewState, []) if rowItem["id"] == "rigroot"][0])
    sayValue("rootDives", [rowItem["dive"] for rowItem in screenModule.levelRowsAt(viewState, []) if rowItem["id"] == "rigroot"][0])
    sayValue("goItem", " ".join(commandItem["label"] for commandItem in screenModule.COMMANDS if commandItem["does"] == ("go", ("rigroot",))))
    sayValue("group", "yes" if any("rigroot" in groupItem and "magic-team" in groupItem for groupItem in screenModule.SECTION_GROUPS) else "no")
    sayValue("under", " ".join(rowItem["id"] for rowItem in screenModule.levelRowsAt(viewState, ["rigroot"])))
    sayValue("underFolder", " ".join(rowItem["id"] for rowItem in screenModule.levelRowsAt(viewState, ["rigroot", "alpha"])))
    selectRoot(viewState, "rigroot")
    turnKeys()
    sayValue("summary", "|".join(viewState.view["lines"]))


attemptStep("rootAndRows", rootAndRows)


## ---- 4. the menu and the status line follow the selection
def followsSelection():
    viewState, textSurface, turnKeys, statusLine = openSession()
    selectRoot(viewState, "manuals")
    turnKeys()
    sayValue("elsewhereStatus", "Zed" in statusLine())
    sayValue("elsewhereMenu", "rigzed" in [commandItem["name"] for commandItem in screenModule.menuItems(viewState, "question") if commandItem])
    sayValue("elsewhereBar", "Question" in "".join(textSurface.cells[0]))
    selectRow(viewState, ["rigroot"], "alpha")
    turnKeys()
    sayValue("folderStatus", "Zed" in statusLine())
    selectRow(viewState, ["rigroot", "alpha"], "beta")
    turnKeys()
    sayValue("rowStatus", "Zed" in statusLine())
    sayValue("rowMenu", "rigzed" in [commandItem["name"] for commandItem in screenModule.menuItems(viewState, "question") if commandItem])
    sayValue("rowBar", "Question" in "".join(textSurface.cells[0]))
    turnKeys("z")
    sayValue("ran", viewState.notice)
    selectRow(viewState, ["rigroot"], "alpha")
    turnKeys()
    sayValue("leftStatus", "Zed" in statusLine())


attemptStep("followsSelection", followsSelection)


## ---- 5. the registries of other features
def checkRegistries():
    viewState, textSurface, turnKeys, statusLine = openSession()
    sayValue("markdownOn", "yes" if "rigroot/alpha:rigitem" in screenModule.MARKDOWN_ON else "no")
    viewState.path = ["rigroot", "alpha"]
    sayValue("rawKeyThere", "yes" if screenModule.commandInView(viewState, screenModule.commandNamed("mode-raw")) else "no")
    viewState.path = ["manuals"]
    registerPlugin({"name": "rigguest", "integrates": {"rigabsent": {"things": ("a", "b")}}})
    sayValue("absentHeld", screenModule.pluginRegistry("rigabsent", "things"))
    sayValue("absentSaid", "yes" if any("rigabsent.things" in noteText for noteText in screenModule.pluginNotes()) else "no")
    registerPlugin({"name": "rigabsent", "registries": {"things": "plain"}})
    sayValue("absentLater", screenModule.pluginRegistry("rigabsent", "things"))
    sayValue("absentSaidAfter", "yes" if any("rigabsent.things" in noteText for noteText in screenModule.pluginNotes()) else "no")


attemptStep("registries", checkRegistries)


## ---- 6. level paths: mounting
def kidPlugin(itemName, mountName):
    declarationItem = {
        "name": itemName,
        "root": {"id": "kid", "label": "Kid", "go": "~K~id", "group": "team"},
        "rows": {"kid": (("deep", "Deep", "kidfolder", True),)},
        "summaries": {"kid": {"lines": "rigSummary"}, "kid/deep": {"lines": "rigSummary"}},
        "reads": {"list:kid": {"operation": ["--kid-list"], "rows": "records"}, "view:kid/deep:kidrow": {"operation": ["--kid-read", "{id}"]},
                  "list:kid/*": {"from": "list:kid"}},
        "commands": ({"name": itemName + "-act", "keys": ("x",), "menu": ("view", 3), "label": "~X~ act", "status": "Act",
                      "views": ("kid", "kid/deep"), "on": ("kid:kidrow", "kid/deep:kidrow"), "only": True, "does": ("action", "rigzed")},),
        "integrates": {"markdown": {"on": ("kid/deep:item",), "help": ("kid:kid-help",)}},
    }
    if mountName:
        declarationItem["mount"] = mountName
    return declarationItem


def stripMount(partText):
    return str(partText).replace("rigroot/parent/", "")


def registeredPaths(mountKind):
    ## what the registries hold of the declaration of kid(), as its paths without the mount: mounted under a plugin (prefix) or at the root

    if mountKind == "mounted":
        rowList = [stripMount(itemKey) for itemKey in screenModule.FIXED_ROWS if itemKey.startswith("rigroot/parent/kid")]
        summaryList = [stripMount(itemKey) for itemKey in screenModule.SUMMARIES if itemKey.startswith("rigroot/parent/kid")]
        readList = [stripMount(itemKey) + "=" + stripMount(screenModule.READS[itemKey]) for itemKey in screenModule.READS if "rigroot/parent/kid" in itemKey]
        onList = [stripMount(placeKey) for placeKey in screenModule.MARKDOWN_ON if placeKey.startswith("rigroot/parent/kid")]
        helpList = [stripMount(placeKey) for placeKey in screenModule.MARKDOWN_HELP if placeKey.startswith("rigroot/parent/kid")]
        itemName = "rigkid-act"
    else:
        rowList = [itemKey for itemKey in screenModule.FIXED_ROWS if itemKey == "kid" or itemKey.startswith("kid/")]
        summaryList = [itemKey for itemKey in screenModule.SUMMARIES if itemKey == "kid" or itemKey.startswith("kid/")]
        readList = [itemKey + "=" + str(screenModule.READS[itemKey]) for itemKey in screenModule.READS if itemKey.partition(":")[2].startswith("kid")]
        onList = [placeKey for placeKey in screenModule.MARKDOWN_ON if placeKey.startswith("kid")]
        helpList = [placeKey for placeKey in screenModule.MARKDOWN_HELP if placeKey.startswith("kid")]
        itemName = "rigkid2-act"
    commandItem = [commandItem for commandItem in screenModule.COMMANDS if commandItem["name"] == itemName][0]
    viewList = [stripMount(levelPath) for levelPath in tuple(commandItem["views"]) + tuple(commandItem["on"])]
    return {"rows": sorted(rowList), "summaries": sorted(summaryList), "reads": sorted(readList), "markdownOn": sorted(onList), "markdownHelp": sorted(helpList), "views": sorted(viewList)}


def checkMounting():
    ## a mount that names no plugin: left out
    registerPlugin(kidPlugin("rigkid", "rigparent"))
    sayValue("unmounted", " ".join(screenModule.PLUGIN_UNMOUNTED))
    sayValue("unmountedBuilt", any(itemKey.startswith("rigparent") or itemKey.endswith("/kid") for itemKey in screenModule.FIXED_ROWS))
    registerPlugin({"name": "rigparent", "mount": "rigfeature", "root": {"id": "parent", "label": "Parent", "group": "team"}})
    sayValue("mountedAfter", " ".join(screenModule.PLUGIN_UNMOUNTED) or "none")
    sayValue("parentRow", " ".join(rowItem[0] for rowItem in screenModule.FIXED_ROWS.get("rigroot", ())))
    mountedPaths = registeredPaths("mounted")
    registerPlugin(kidPlugin("rigkid2", None))
    plainPaths = registeredPaths("plain")
    for itemName in mountedPaths:
        sayValue("mount." + itemName, "same" if mountedPaths[itemName] == plainPaths[itemName] and mountedPaths[itemName] else "differs: %s / %s" % (mountedPaths[itemName], plainPaths[itemName]))
    sayValue("mountCounts", " ".join("%s=%d" % (itemName, len(mountedPaths[itemName])) for itemName in sorted(mountedPaths)))
    viewState, textSurface, turnKeys, statusLine = openSession()
    sayValue("reachable", " ".join(rowItem["id"] for rowItem in screenModule.levelRowsAt(viewState, ["rigroot", "parent", "kid"])))


attemptStep("mounting", checkMounting)


## ---- 7. the buttons work whatever window has the keys
def checkButtons():
    viewState, textSurface, turnKeys, statusLine = openSession()
    turnKeys()
    sayValue("focusFirst", viewState.focus)
    sayValue("wrapFirst", "yes" if viewState.wrap else "no")
    sayValue("statusBefore", "Cut" in statusLine())
    turnKeys("w")
    sayValue("wrapAfter", "yes" if viewState.wrap else "no")
    sayValue("noRefusal", "other window" not in viewState.notice)
    sayValue("statusAfter", "Wrap" in statusLine())
    turnKeys("w")
    sayValue("wrapBack", "yes" if viewState.wrap else "no")
    sayValue("menuItem", "wrap" in [commandItem["name"] for commandItem in screenModule.menuItems(viewState, "view") if commandItem and screenModule.commandApplies(viewState, commandItem)])
    turnKeys("TAB")
    sayValue("focusView", viewState.focus)
    turnKeys("w")
    sayValue("wrapFromView", "yes" if viewState.wrap else "no")


attemptStep("buttons", checkButtons)


## ---- 7. every button of a view works whichever window has the keys; the keys of navigation stay with the window that has them
def anyButton():
    registerPlugin({
        "name": "rigbutton", "root": {"id": "rigbutton", "label": "Rig Button", "group": "team"},
        "rows": {"rigbutton": (("r1", "Row One", "rigrow", False),)},
        "commands": (
            {"name": "rigbtn", "keys": ("q",), "menu": ("question", 3), "label": "R~q~ig button", "status": "Btn", "window": "list",
             "views": ("rigbutton",), "does": ("action", "rigzed")},
            {"name": "rigentry", "keys": ("ENTER",), "label": "Ent~r~y", "status": "Entry", "window": "list", "views": ("rigbutton",),
             "on": ("rigbutton:rigrow",), "only": True, "does": ("action", "rigentered")},
        ),
    })
    viewState, textSurface, turnKeys, statusLine = openSession()
    selectRow(viewState, ["rigbutton"], "r1")
    turnKeys("TAB")
    sayValue("btnFocus", viewState.focus)
    sayValue("btnStatusLeft", "q Btn" in statusLine())
    sayValue("btnEntryStatusLeft", "Entry" in statusLine())
    turnKeys("q")
    sayValue("btnLeft", viewState.notice)
    viewState.notice = ""
    turnKeys("ENTER")
    sayValue("btnEnterLeft", "[%s]" % viewState.notice)
    turnKeys("TAB", "ENTER")
    sayValue("btnEnterList", "%s %s" % (viewState.focus, viewState.notice))
    viewState.notice = ""
    turnKeys("q")
    sayValue("btnList", viewState.notice)
    sayValue("btnMenuLeft", "rigbtn" in [commandItem["name"] for commandItem in screenModule.menuItems(viewState, "question") if commandItem and screenModule.commandApplies(viewState, commandItem)])


attemptStep("anyButton", anyButton)


## ---- 8. the views keep their keys
def checkClashes():
    sayValue("clashWith", "|".join(screenModule.keyClashes()) or "none")
    nameList = commandNames()
    recordCount = len(screenModule.PLUGIN_RECORDS)
    try:
        registerPlugin({"name": "rigclash", "root": {"id": "rigclash", "label": "Rig Clash", "group": "team"},
                        "commands": ({"name": "rigclashed", "keys": ("a",), "menu": ("view", 1), "label": "Cl~a~sh", "status": "Clash",
                                      "views": ("rigclash",), "does": ("action", "rigzed")},)})
        sayValue("refused", "no")
    except Exception as stepFailure:
        sayValue("refused", "%s" % type(stepFailure).__name__)
        sayValue("refusedNames", "yes" if "rigclashed" in str(stepFailure) and "filter" in str(stepFailure) else "no: %s" % str(stepFailure)[:200])
    sayValue("kept", "yes" if commandNames() == nameList and len(screenModule.PLUGIN_RECORDS) == recordCount and "rigclash" not in screenModule.PLUGIN_BASES else "no")
    ## the layered form is no clash: its rows' own key, ahead of the generic one
    registerPlugin({"name": "rigenter", "root": {"id": "rigenter", "label": "Rig Enter", "group": "team"},
                           "commands": ({"name": "rigentered", "keys": ("ENTER",), "label": "E~n~ter", "status": "Enter", "views": ("rigenter",),
                                         "on": ("rigenter:rigrow",), "only": True, "does": ("action", "rigzed")},)})
    sayValue("layered", "yes" if "rigentered" in commandNames() else "no")
    try:
        registerPlugin({"name": "rigfeature"})
        sayValue("twice", "no")
    except Exception as stepFailure:
        sayValue("twice", type(stepFailure).__name__)
    try:
        screenModule.registerPlugin({"name": "rigrig"})
        sayValue("noapps", "none")
    except Exception as stepFailure:
        sayValue("noapps", "%s: %s" % (type(stepFailure).__name__, stepFailure))


attemptStep("clashes", checkClashes)
RIGPROBE
rigOut="$( python3 -I -B "$rigTmp/probe.py" "$rigScreen" "$rigDriver" "$rigPackage" 2>&1 )"
rigVal(){ ## name -- the value of the first `<name>=` line, or `-` where there is none
	local rigLine
	rigLine="$( printf '%s\n' "$rigOut" | LC_ALL=C sed -n "s/^$1=//p" | sed -n 1p )"
	[ -n "$rigLine" ] || rigLine="$( printf '%s\n' "$rigOut" | LC_ALL=C sed -n "s/^$1\.error=/error: /p" | sed -n 1p )"
	printf '%s\n' "${rigLine:--}"
}
rigErr(){ ## probe name -- the error a probe step ended with, or `none`
	local rigLine
	rigLine="$( printf '%s\n' "$rigOut" | LC_ALL=C sed -n "s/^$1\.error=//p" | sed -n 1p )"
	printf '%s\n' "${rigLine:-none}"
}

echo "-- 1, 2, 3. the root, its sub-items, its summary --"
rigAssert "the stand-in feature registers itself (registerPlugin)" "$( rigErr register ) $( rigVal registered )" "none yes"
rigAssert "its own root selection item stands in the root list, labelled and entered into" "$( rigVal rootRow ) / $( rigVal rootLabel ) / $( rigVal rootDives ) / $( rigErr rootAndRows )" "yes / Rig Root / True / none"
rigAssert "its item of the Go menu is there, and its root is in the group of the work of the team" "$( rigVal goItem ) / $( rigVal group )" "Rig ~R~oot / yes"
rigAssert "sub-items stand under it, and under a folder of its own" "$( rigVal under ) / $( rigVal underFolder )" ".. alpha / .. beta"
rigAssert "what the left window shows of its folder is made by the plugin's own function" "$( rigVal summary )" "rig summary of Rig Root"

echo "-- 4. the menu and the status line follow the selection --"
rigAssert "elsewhere the plugin's key is in no menu, in no menu of the bar and in no status line" "$( rigVal elsewhereStatus ) / $( rigVal elsewhereMenu ) / $( rigVal elsewhereBar )" "False / False / False"
rigAssert "on a folder of the plugin, which is not a row its command acts on, the key is in no status line" "$( rigVal folderStatus ) / $( rigVal leftStatus )" "False / False"
rigAssert "on a row its command acts on, the status line names the key, and the bar has the menu that holds the command" "$( rigVal rowStatus ) / $( rigVal rowMenu ) / $( rigVal rowBar )" "True / True / True"
rigAssert "its key runs the plugin's action on that row" "$( rigVal ran )" "zed on beta"

echo "-- 5. the registries of other features --"
rigAssert "what the plugin puts in the registry of the Markdown view stands there, and the raw mode key applies at that level" "$( rigVal markdownOn ) / $( rigVal rawKeyThere ) / $( rigErr registries )" "yes / yes / none"
rigAssert "a registry no plugin offers gets nothing, and the build says so; the plugin is registered all the same" "$( rigVal absentHeld ) / $( rigVal absentSaid )" "[] / yes"
rigAssert "once the feature registers its registry, what was put for it stands there, and the build no longer says it was left out" "$( rigVal absentLater ) / $( rigVal absentSaidAfter )" "['a', 'b'] / no"

echo "-- 6. level paths: a mount moves every path with it --"
rigAssert "a mount that names no plugin leaves the plugin out, and it is built once that plugin registers" "$( rigVal unmounted ) / $( rigVal unmountedBuilt ) / $( rigVal mountedAfter )" "rigkid / False / none"
rigAssert "the mounted root is a sub-item of the plugin it stands under" "$( rigVal parentRow )" "alpha parent"
rigAssert "FIXED_ROWS, SUMMARIES, READS, MARKDOWN_ON, MARKDOWN_HELP and the views of its commands carry the mount, and are the paths of the same declaration at the root with the prefix, nothing else different" \
	"$( rigVal mount.rows ) / $( rigVal mount.summaries ) / $( rigVal mount.reads ) / $( rigVal mount.markdownOn ) / $( rigVal mount.markdownHelp ) / $( rigVal mount.views )" "same / same / same / same / same / same"
rigAssert "and each holds what the declaration says" "$( rigVal mountCounts )" "markdownHelp=1 markdownOn=1 reads=3 rows=1 summaries=2 views=4"
rigAssert "the level under the mount is reachable in the list" "$( rigVal reachable ) / $( rigErr mounting )" ".. deep / none"

echo "-- 7. buttons --"
rigAssert "with the list holding the keys the status line names the cut of the lines (w), and w cuts them" "$( rigVal focusFirst ) $( rigVal wrapFirst ) $( rigVal statusBefore ) $( rigVal wrapAfter )" "list yes True no"
rigAssert "no refusal about the other window, and the status line then names the wrap" "$( rigVal noRefusal ) $( rigVal statusAfter )" "True True"
rigAssert "w wraps them again, and the menu holds the command as one that applies" "$( rigVal wrapBack ) $( rigVal menuItem )" "yes True"
rigAssert "and from the left window it works as before" "$( rigVal focusView ) $( rigVal wrapFromView )" "view no"

rigAssert "every button works whichever window has the keys: a command of the list alone, with a key that is no key of navigation, is named in the status line and runs from the left window, and from the list" "$( rigVal btnFocus ) $( rigVal btnStatusLeft ) / $( rigVal btnLeft ) / $( rigVal btnList ) / $( rigVal btnMenuLeft ) / $( rigErr anyButton )" "view True / zed on r1 / zed on r1 / True / none"
rigAssert "a key of navigation stays with the window that has the keys: Enter in the left window does not run the list's command and the status line does not name it, in the list it runs" "$( rigVal btnEntryStatusLeft ) / $( rigVal btnEnterLeft ) / $( rigVal btnEnterList )" "False / [] / list entered r1"

echo "-- 8. the views keep their keys --"
rigAssert "no two commands of one view and one window share a key with nothing to tell them apart, in the screen as it is and with the plugins of the rig" "$( rigVal clashBefore ) / $( rigVal clashWith )" "none / none"
rigAssert "a plugin whose command takes the key of another in its view is refused with an error that names both" "$( rigVal refused ) $( rigVal refusedNames )" "PluginError yes"
rigAssert "and the registries stay as they were" "$( rigVal kept )" "yes"
rigAssert "a command that is only on rows of its own, with a key the generic command of the view has, is no clash" "$( rigVal layered )" "yes"
rigAssert "a name registered twice is refused" "$( rigVal twice )" "PluginError"
rigAssert "a plugin that names no app of the console is refused, and the refusal names it" "$( rigVal noapps | grep -c -e PluginError -e 'plugin rigrig declares no' )" "1"

echo "-- 9. every app feature is a plugin --"
rigAssert "the features are registered as plugins: the roots in the order of the list, Pending Questions second after the Dashboard, and the plugins that stand under Magic-Team (Agents), Launchpad among them" "$( rigVal ten ) / $( rigVal sections | cut -d' ' -f1-10 )" "dashboard pending magic-team activity launch team teamdata places consoles settings configuration manuals / dashboard pending magic-team places consoles workspace machine settings configuration features"
rigAssert "each is registered by its own part, once" "$( rigVal ownParts )" "activity:True configuration:True consoles:True dashboard:True launch:True magic-team:True manuals:True pending:True places:True settings:True team:True teamdata:True"
rigAssert "no table of the roots, the rows, the summaries, the reads, the Markdown places or the Go levels is left in Roots.py or Windows.py" "$( rigVal noTables )" "none"

if [ "$rigFailCount" -ne 0 ] ; then
	echo "⛔ MANAGER SCREEN PLUGIN CHECK FAILED: $rigFailCount of $(( rigPassCount + rigFailCount )) assertion(s)" >&2 ; exit 1
fi
printf 'MANAGER_SCREEN_PLUGIN: OK (%d assertions, offline, stand-in terminal)\n' "$rigPassCount"
