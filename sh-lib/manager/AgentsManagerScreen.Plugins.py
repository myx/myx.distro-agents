## AgentsManagerScreen.Plugins.py -- the plugin mechanism: how an app feature of the console puts itself on the screen and into the registries of the others. A part of the manager screen (LocalManagerScreen.py of `myx.distro-.local`): that file executes it, in its own namespace and in the order of its PARTS, and it is never run by itself.
## A plugin is one declaration made by registerPlugin at the end of its own part; every key but "name" is optional: name, mount (the plugin whose root this one's root stands under), root (id, label, go, group of ROOT_GROUPS, when, spaceAfter), rows (FIXED_ROWS), summaries (SUMMARIES), reads (READS), derived (DERIVED), focus (FOCUS), counted (COUNTED), commands (with views, on, except, window, after, with, exceptWith), go, registries (kind `place`, `level` or `plain`), integrates, and apps (the console apps that keep it).
## The registries the rest of the screen reads are built from the plugins registered and from ENGINE_COMMANDS, and from nothing else. A level is a path of ids, root first, `a/b/c` (`*` for the id of a record), written as if the plugin stood at the root of the list; a mount puts its plugin's root path ahead of every one, and `@name/rest` is the path `rest` below the root of the plugin of that name, left out where that plugin is not registered.
## A name registered twice, a root in no group, and a command whose key clashes in a view (keyClashes) are refused by an error and the registries stay as they were; a mount that names no plugin registered leaves the plugin out of the build until that one is (PLUGIN_UNMOUNTED).

class PluginError(Exception):
    pass


## The groups the roots of the list fall in, in their order: a spacer stands between two groups (spacersAt). A root names its group.
ROOT_GROUPS = ("watch", "team", "places", "setup", "manuals")
## The ids of the roots a spacer stands under, inside the folder they are mounted in (a root names it by "spaceAfter"): the Launchpad is set apart from the members under it (spacersAt).
SPACED_AFTER = []

## The plugins as they were registered, in order.
PLUGIN_RECORDS = []
## What the last build made of the plugins: each root's path by name, the unmounted ones, what it left out and why (PLUGIN_NOTES); the registries by feature and registry (REGISTRY_KINDS, REGISTRIES); the READS keys the plugins put there.
PLUGIN_BASES = {}
PLUGIN_UNMOUNTED = []
PLUGIN_NOTES = []
REGISTRY_KINDS = {}
REGISTRIES = {}
PLUGIN_READ_KEYS = []
## The last build, whole, to go back to where a build is refused.
PLUGIN_BUILT = None
## Whether the parts are all loaded: only then can a build tell a clash of keys, which asks the parts that come after this one.
PLUGINS_READY = False

## The roots of the list, each (id, label); their groups; the roots that stand only where what they show is there, by path, with the function that says so and why their `Go` item does nothing elsewhere (SECTIONS_WHEN); and the roots standing now (SECTIONS_NOW).
SECTIONS = []
SECTION_GROUPS = ()
SECTIONS_WHEN = {}
SECTIONS_NOW = []
## The rows a level always holds, ahead of the rows its operation gives: id, what it shows as, kind, whether Enter dives into it.
FIXED_ROWS = {}
## What the left window shows of a folder while its row is selected, made from its rows in a form of its kind by the function "lines" names (folderSummary).
SUMMARIES = {}
## The rows of a level that no read fills, by the function that gives them (the "derived" of a plugin).
DERIVED = {}
## What the left window shows of a row selected at a level, by the function that gives it (the "focus" of a plugin).
FOCUS = {}
## The number the row that opens a level shows after its label, by the function that gives it (the "counted" of a plugin).
COUNTED = {}
GO_MORE = []
## The registries the engine's own features offer: `alphabetical`, the lists whose rows the user may have by name (orderedRows); `on` and `help` of the Markdown view, the places of the texts and of the tooling's help that are drawn rendered (markdownLines).
ALPHABETICAL = ()
MARKDOWN_ON = ()
MARKDOWN_HELP = ()


## The number keys that take the list to a level: the roots have theirs by their order as shown (SECTIONS_NOW), the first 1, given again whenever a root comes or goes (commandKeys asks at every lookup); the GO_MORE levels follow the last root; each number has its Alt with it, and the ninth is the last.
def goKeys(pathValue):
    shownLevels = [(sectionId,) for sectionId in SECTIONS_NOW] + list(GO_MORE)
    if tuple(pathValue) not in shownLevels:
        return ()
    keyNumber = shownLevels.index(tuple(pathValue)) + 1
    return (str(keyNumber), "ALT-%d" % keyNumber) if keyNumber <= 9 else ()


## The level, as the path `a/b/c` the registries and the state know it by, of a plugin's root or of what is below it (`below`, written from the root down, `*/sessions`); None where no plugin of that name is registered.
def pluginLevel(pluginName, belowPath=""):
    baseSteps = PLUGIN_BASES.get(pluginName)
    if baseSteps is None:
        return None
    return "/".join(list(baseSteps) + ([belowPath] if belowPath else []))


## The same as the list of the steps of the path.
def pluginPath(pluginName, belowPath=""):
    levelPath = pluginLevel(pluginName, belowPath)
    return None if levelPath is None else levelPath.split("/")


## The rows the last good read of a plugin's level gave, or none where the plugin is not there.
def pluginRows(screenState, pluginName, belowPath=""):
    levelPath = pluginLevel(pluginName, belowPath)
    return screenState.rows.get(levelPath, ()) if levelPath is not None else ()


## The plugin whose root a path is at or under, the deepest such one, and the steps of the path below that root; (None, the path) where it is at no plugin's root.
def pluginAt(pathValue):
    pathValue = list(pathValue)
    bestName = None
    for pluginName, baseSteps in PLUGIN_BASES.items():
        if baseSteps and pathValue[:len(baseSteps)] == list(baseSteps) and (bestName is None or len(baseSteps) > len(PLUGIN_BASES[bestName])):
            bestName = pluginName
    return (bestName, pathValue[len(PLUGIN_BASES[bestName]):]) if bestName else (None, pathValue)


## What the registry of a feature holds now, in the order it was put in: nothing where the feature or the registry is not there.
def pluginRegistry(featureName, registryName):
    return list(REGISTRIES.get((featureName, registryName), ()))


## Why a build left something out, one line each, in the order it did.
def pluginNotes():
    return list(PLUGIN_NOTES)


## A path a plugin declared, as the registries name it: below its mount; `@name/rest` as the rest below the root of that plugin, None where it is not registered.
def pluginPathOf(stepList, pathText, baseMap):
    if pathText.startswith("@"):
        otherName, slashChar, restPath = pathText[1:].partition("/")
        if otherName not in baseMap:
            return None
        return "/".join(list(baseMap[otherName]) + (restPath.split("/") if restPath else []))
    return "/".join(list(stepList) + pathText.split("/")) if pathText else ""


## A place, `level:kind`, as the registries name it.
def pluginPlaceOf(stepList, pathText, baseMap):
    levelPath, colonChar, kindName = pathText.partition(":")
    expandedPath = pluginPathOf(stepList, levelPath, baseMap)
    return None if expandedPath is None else expandedPath + colonChar + kindName


## A key of READS, with its level as the registries name it. A key that names no level (`full:key`, `plan:kill:session`) stands as it is.
def pluginReadKeyOf(stepList, keyName, baseMap):
    kindName, colonChar, restPath = keyName.partition(":")
    if kindName in ("list", "each"):
        levelPath = pluginPathOf(stepList, restPath, baseMap)
        return None if levelPath is None else kindName + colonChar + levelPath
    if kindName in ("view", "feed", "acts", "fact") and restPath.partition(":")[0]:
        placeName = pluginPlaceOf(stepList, restPath, baseMap)
        return None if placeName is None else kindName + colonChar + placeName
    return keyName


## The plugins in the order they are built in: in the order registered, a plugin after the one it is mounted under; and the path of each plugin's root and of the level its declarations are written under.
def pluginsOrdered():
    orderedList = []
    baseMap = {}
    stepList = {}
    waitingList = list(PLUGIN_RECORDS)
    while waitingList:
        pluginRec = next((heldItem for heldItem in waitingList if heldItem.get("mount") is None or heldItem["mount"] in baseMap), None)
        if pluginRec is None:
            break
        mountName = pluginRec.get("mount")
        stepList[pluginRec["name"]] = tuple(baseMap[mountName]) if mountName is not None else ()
        baseMap[pluginRec["name"]] = stepList[pluginRec["name"]] + ((pluginRec["root"]["id"],) if pluginRec.get("root") else ())
        orderedList.append(pluginRec)
        waitingList.remove(pluginRec)
    return orderedList, baseMap, stepList, [pluginRec["name"] for pluginRec in waitingList]


## Everything the plugins declare, built into the registries from scratch; a path of another plugin that is not registered, and a registry that no plugin offers, leave what names them out and are said in PLUGIN_NOTES.
def pluginsBuilt():
    orderedList, baseMap, stepsOf, unmountedList = pluginsOrdered()
    buildResult = {"bases": baseMap, "unmounted": unmountedList, "notes": [], "spaced": [], "sections": [], "groups": dict((groupName, []) for groupName in ROOT_GROUPS),
             "when": {}, "rows": {}, "summaries": {}, "focus": {}, "counted": {}, "derived": {}, "reads": {}, "goMore": [], "registries": {}, "kinds": {}}
    noteList = buildResult["notes"]
    kindMap = buildResult["kinds"]
    for pluginRec in orderedList:
        for registryName, kindName in pluginRec.get("registries", {}).items():
            kindMap[(pluginRec["name"], registryName)] = kindName
    registryMap = buildResult["registries"] = dict(((featureName, registryName), []) for featureName, registryName in kindMap)
    goCommands = []
    goMore = []
    for pluginRec in orderedList:
        pluginName = pluginRec["name"]
        stepList = stepsOf[pluginName]
        rootSpec = pluginRec.get("root")
        if rootSpec:
            if not stepList:
                buildResult["sections"].append((rootSpec["id"], rootSpec["label"]))
                if rootSpec.get("group") not in buildResult["groups"]:
                    raise PluginError("plugin %s: the root %s is in no group of ROOT_GROUPS (%s)" % (pluginName, rootSpec["id"], ", ".join(ROOT_GROUPS)))
                buildResult["groups"][rootSpec["group"]].append(rootSpec["id"])
            else:
                buildResult["rows"]["/".join(stepList)] = buildResult["rows"].get("/".join(stepList), ()) + ((rootSpec["id"], rootSpec["label"], "section", True),)
            if rootSpec.get("spaceAfter"):
                buildResult["spaced"].append(rootSpec["id"])
            if rootSpec.get("when"):
                buildResult["when"]["/".join(baseMap[pluginName])] = rootSpec["when"]
            if rootSpec.get("go"):
                goCommands.append({"name": rootSpec["id"], "keys": (), "menu": ("go", 1), "label": rootSpec["go"], "does": ("go", tuple(baseMap[pluginName]))})
        for levelPath, rowList in pluginRec.get("rows", {}).items():
            pathValue = pluginPathOf(stepList, levelPath, baseMap)
            if pathValue is not None:
                buildResult["rows"][pathValue] = buildResult["rows"].get(pathValue, ()) + tuple(rowList)
        for levelPath, formSpec in pluginRec.get("summaries", {}).items():
            pathValue = pluginPathOf(stepList, levelPath, baseMap)
            if pathValue is not None:
                ## the level whose read gave the chapters of a help is a path too
                buildResult["summaries"][pathValue] = dict(formSpec, chapters=pluginPathOf(stepList, formSpec["chapters"], baseMap)) if "chapters" in formSpec else formSpec
        for levelPath, levelFunc in pluginRec.get("derived", {}).items():
            pathValue = pluginPathOf(stepList, levelPath, baseMap)
            if pathValue is not None:
                buildResult["derived"][pathValue] = levelFunc
        for levelPath, levelFunc in pluginRec.get("focus", {}).items():
            pathValue = pluginPathOf(stepList, levelPath, baseMap)
            if pathValue is not None:
                buildResult["focus"][pathValue] = levelFunc
        for levelPath, levelFunc in pluginRec.get("counted", {}).items():
            pathValue = pluginPathOf(stepList, levelPath, baseMap)
            if pathValue is not None:
                buildResult["counted"][pathValue] = levelFunc
        for keyName, entryItem in pluginRec.get("reads", {}).items():
            readKey = pluginReadKeyOf(stepList, keyName, baseMap)
            if readKey is None:
                noteList.append("plugin %s: the read %s names a plugin that is not registered" % (pluginName, keyName))
                continue
            if entryItem is not None:
                entryItem = dict(entryItem)
                if "from" in entryItem:
                    entryItem["from"] = pluginReadKeyOf(stepList, entryItem["from"], baseMap)
                if "also" in entryItem:
                    entryItem["also"] = tuple(foundItem for foundItem in (pluginReadKeyOf(stepList, alsoKey, baseMap) for alsoKey in entryItem["also"]) if foundItem is not None)
            buildResult["reads"][readKey] = entryItem
        for commandItem in pluginRec.get("go", ()):
            pathValue = pluginPathOf(stepList, commandItem["path"], baseMap)
            if pathValue is not None:
                goMore.append({"name": commandItem["name"], "keys": (), "menu": ("go", 2), "label": commandItem["label"],
                               "does": ("go", tuple(pathValue.split("/")))})
        for featureName, heldItem in pluginRec.get("integrates", {}).items():
            for registryName, entryList in heldItem.items():
                kindName = kindMap.get((featureName, registryName))
                if kindName is None:
                    noteList.append("plugin %s: %s.%s is offered by no plugin registered, nothing is put in it" % (pluginName, featureName, registryName))
                    continue
                for entryItem in entryList:
                    foundItem = pluginPlaceOf(stepList, entryItem, baseMap) if kindName == "place" else pluginPathOf(stepList, entryItem, baseMap) if kindName == "level" else entryItem
                    if foundItem is not None:
                        registryMap[(featureName, registryName)].append(foundItem)
    buildResult["goMore"] = [commandItem["does"][1] for commandItem in goMore]
    addedCommands = []
    for pluginRec in orderedList:
        for commandItem in pluginRec.get("commands", ()):
            madeCommand = dict(commandItem)
            for fieldName in ("views", "except"):
                if fieldName in commandItem:
                    madeCommand[fieldName] = tuple(foundItem for foundItem in (pluginPathOf(stepsOf[pluginRec["name"]], levelPath, baseMap) for levelPath in commandItem[fieldName]) if foundItem is not None)
            if "on" in commandItem:
                madeCommand["on"] = tuple(foundItem for foundItem in (pluginPlaceOf(stepsOf[pluginRec["name"]], placeName, baseMap) for placeName in commandItem["on"]) if foundItem is not None)
            addedCommands.append(madeCommand)
    engineList = [dict(commandItem) for commandItem in ENGINE_COMMANDS]
    for commandItem in engineList + addedCommands:
        for featureName, registryName in commandItem.pop("with", ()):
            if (featureName, registryName) in kindMap:
                heldItem = registryMap[(featureName, registryName)]
                commandItem["views"] = tuple(commandItem.get("views", ())) + tuple(entryItem.partition(":")[0] for entryItem in heldItem)
                if kindMap[(featureName, registryName)] == "place":
                    commandItem["on"] = tuple(commandItem.get("on", ())) + tuple(heldItem)
        for featureName, registryName in commandItem.pop("exceptWith", ()):
            commandItem["except"] = tuple(commandItem.get("except", ())) + tuple(registryMap.get((featureName, registryName), ()))
    commandList = engineList
    standingMap = {}
    for commandItem in addedCommands:
        anchorName = commandItem.pop("after", "exit")
        behindName = standingMap.get(anchorName, anchorName)
        insertAt = next((listIdx for listIdx, heldItem in enumerate(commandList) if heldItem["name"] == behindName), len(commandList) - 1)
        commandList.insert(insertAt + 1, commandItem)
        standingMap[anchorName] = commandItem["name"]
    placeName = next((listIdx for listIdx, heldItem in enumerate(commandList) if heldItem["name"] == "line-up"), len(commandList))
    commandList[placeName:placeName] = goCommands + goMore
    buildResult["commands"] = commandList
    return buildResult


## Puts a build in the registries: the objects that other parts hold stay the same ones, changed in place.
def pluginsApplied(buildResult):
    global SECTION_GROUPS, ALPHABETICAL, MARKDOWN_ON, MARKDOWN_HELP, PLUGIN_BUILT
    ## The root list follows the groups (ROOT_GROUPS), and within a group the order the plugins registered in: a root a later part registers stands with its group, and Manuals stays last.
    sectionLabels = dict(buildResult["sections"])
    SECTIONS[:] = [(rootId, sectionLabels[rootId]) for groupName in ROOT_GROUPS for rootId in buildResult["groups"][groupName]]
    SECTION_GROUPS = tuple(tuple(buildResult["groups"][groupName]) for groupName in ROOT_GROUPS if buildResult["groups"][groupName])
    SECTIONS_WHEN.clear()
    SECTIONS_WHEN.update(buildResult["when"])
    SPACED_AFTER[:] = buildResult["spaced"]
    FIXED_ROWS.clear()
    FIXED_ROWS.update(buildResult["rows"])
    SUMMARIES.clear()
    SUMMARIES.update(buildResult["summaries"])
    FOCUS.clear()
    FOCUS.update(buildResult["focus"])
    COUNTED.clear()
    COUNTED.update(buildResult["counted"])
    DERIVED.clear()
    DERIVED.update(buildResult["derived"])
    ## a read a test set on the screen stands, until a plugin that names it is registered
    for keyName in PLUGIN_READ_KEYS:
        READS.pop(keyName, None)
    PLUGIN_READ_KEYS[:] = list(buildResult["reads"])
    READS.update(buildResult["reads"])
    GO_MORE[:] = buildResult["goMore"]
    COMMANDS[:] = buildResult["commands"]
    PLUGIN_BASES.clear()
    PLUGIN_BASES.update(buildResult["bases"])
    PLUGIN_UNMOUNTED[:] = buildResult["unmounted"]
    PLUGIN_NOTES[:] = buildResult["notes"]
    REGISTRY_KINDS.clear()
    REGISTRY_KINDS.update(buildResult["kinds"])
    REGISTRIES.clear()
    REGISTRIES.update(buildResult["registries"])
    SECTIONS_NOW[:] = [sectionId for sectionId, sectionLabel in SECTIONS if sectionId not in SECTIONS_WHEN]
    ALPHABETICAL = tuple(REGISTRIES.get(("list", "alphabetical"), ()))
    MARKDOWN_ON = tuple(REGISTRIES.get(("markdown", "on"), ()))
    MARKDOWN_HELP = tuple(REGISTRIES.get(("markdown", "help"), ()))
    for commandItem in COMMANDS:
        if commandItem["does"][0] == "go":
            commandItem["keys"] = goKeys(commandItem["does"][1])
    PLUGIN_BUILT = buildResult


## A plugin registered: recorded. While the parts load it only records, and the registries are built once when they are all loaded (pluginsReady); a plugin registered after that is put in at once, and a clash refuses it with the registries as they were. A name registered twice, and a plugin that declares no `apps`, are refused.
def registerPlugin(pluginRec):
    if not pluginRec.get("name"):
        raise PluginError("a plugin has a name")
    ## The apps that keep this plugin: `apps`, a tuple of APP_NAMES, declared beside the plugin itself; a plugin that declares none is refused, the refusal naming it.
    appList = pluginRec.get("apps")
    if not appList:
        raise PluginError("plugin %s declares no \"apps\": name the console apps that keep it, one or more of %s" % (pluginRec["name"], ", ".join(APP_NAMES)))
    ## An app this plugin does not name keeps nothing of it, so a part that loads but names no app of this start registers nothing.
    if SCREEN_APP not in appList:
        return
    if any(recordItem["name"] == pluginRec["name"] for recordItem in PLUGIN_RECORDS):
        raise PluginError("plugin %s is registered already" % pluginRec["name"])
    PLUGIN_RECORDS.append(pluginRec)
    if PLUGINS_READY:
        builtBefore = PLUGIN_BUILT
        pluginsApplied(pluginsBuilt())
        clashList = keyClashes()
        if clashList:
            if builtBefore is not None:
                pluginsApplied(builtBefore)
            PLUGIN_RECORDS.remove(pluginRec)
            raise PluginError("plugin %s: %s" % (pluginRec["name"], "; ".join(clashList)))


## The parts are all loaded: the registries are built once from every plugin registered, and the keys of the views are asked not to clash (LocalManagerScreen.py).
def pluginsReady():
    global PLUGINS_READY
    PLUGINS_READY = True
    pluginsApplied(pluginsBuilt())
    clashList = keyClashes()
    if clashList:
        raise PluginError("; ".join(clashList))


## ---- the keys of the views do not clash ----

## One line for each pair of COMMANDS that take a key together in one view and one window with nothing to tell which is meant: a command `only` on some rows takes its key on those rows alone, two `only` commands clash where their rows are the same, and one that `tells` or `asks` is told from the other by what its action acts on (ACTION_FITS).
def keyClashes():
    foundItem = []
    ## Every level a command could be at: those the list has and those a command names.
    levelSet = set([""]) | set(FIXED_ROWS) | set(sectionId for sectionId, sectionLabel in SECTIONS)
    for commandItem in COMMANDS:
        levelSet.update(commandItem.get("views", ()))
        levelSet.update(commandItem.get("except", ()))
    for listIdx, firstCommand in enumerate(COMMANDS):
        for secondCommand in COMMANDS[listIdx + 1:]:
            sharedKeys = set(commandKeys(firstCommand)) & set(commandKeys(secondCommand))
            if not sharedKeys:
                continue
            windowPair = (commandWindow(firstCommand), commandWindow(secondCommand))
            ## a key of navigation is the window's that has the keys; any other is a button of every window
            sharedKeys = set(keyName for keyName in sharedKeys if keyName not in NAVIGATION_KEYS or windowPair[0] is None or windowPair[1] is None or windowPair[0] == windowPair[1])
            if not sharedKeys or firstCommand.get("tells") or secondCommand.get("tells") or firstCommand.get("asks") or secondCommand.get("asks"):
                continue
            if bool(firstCommand.get("only")) != bool(secondCommand.get("only")) or (firstCommand.get("only") and not set(firstCommand["on"]) & set(secondCommand["on"])):
                continue
            whereLevels = ((set(firstCommand["views"]) if "views" in firstCommand else levelSet) - set(firstCommand.get("except", ()))) & ((set(secondCommand["views"]) if "views" in secondCommand else levelSet) - set(secondCommand.get("except", ())))
            if whereLevels:
                foundItem.append("the commands %s and %s both take the key %s at %s" % (firstCommand["name"], secondCommand["name"], sorted(sharedKeys)[0], sorted(whereLevels)[0]))
    return foundItem
