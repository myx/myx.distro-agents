##
## AgentsManagerScreen.CliPresets.py -- `CLI Presets and Tiers` of the root Configuration: which CLI service each member starts on, as a use case and not as variables. Its summary shows two compact tables, the presets and the assigned tiers, and its two folders, `CLI Service Presets` and `Member Tier Assignments`, show each more of its own.
## The keys are the tasks: `n` adds a preset, `e` edits one (Enter does as well, on the selected preset, in the form of its own kind), `f` uses a preset for a member, `a` assigns a tier, `D` deletes a preset, `s` selects the CLI the machine has. The variables of a preset are Scope Settings' (LocalManagerScreen.Scopes.py of `.local`).
## A part of the manager screen (LocalManagerScreen.py of `myx.distro-.local`): that file executes it in its own namespace, in the order of its PARTS, and it is never run by itself. The screen writes no file: --manager-scope-set, --manager-preset-delete and the wizard's --manager-wizard-apply do.
##

## The fields of a `preset` row of `--manager-preset-list` after the six of a scope's, and of a `tier` row.
PRESET_FIELDS = ("extends", "service", "model", "effort", "used")
TIER_FIELDS = ("low", "normal", "high")
## the order and the titles the screen shows the three tiers by (the keys they are stored in are unchanged)
TIER_KEYS = (("SPAWN_TIER_NORMAL", "normal", "Default / Normal"), ("SPAWN_TIER_HIGH", "high", "High / Heavy"), ("SPAWN_TIER_LOW", "low", "Low / Easy"))


def parsePresetRows(readKey, levelPath, printedText):
    rowList = []
    for printedLine in printedText.split("\n"):
        rowFields = printedLine.split("\t")
        if rowFields[0] != "preset" or len(rowFields) < 1 + len(SCOPE_FIELDS) + len(PRESET_FIELDS):
            continue
        scopeItem = dict(zip(SCOPE_FIELDS, rowFields[1:1 + len(SCOPE_FIELDS)]))
        presetItem = dict(zip(PRESET_FIELDS, rowFields[1 + len(SCOPE_FIELDS):]))
        itemName = unspaced(scopeItem["label"]).replace("Agents: preset-", "", 1)
        rowItem = newRow(scopeItem["id"], itemName, "preset", False, rowFields)
        rowItem["scope"] = scopeItem
        rowItem["preset"] = dict(presetItem, name=itemName)
        rowItem["tail"] = ("extends " + presetItem["extends"]) if absent(presetItem["extends"]) else absent(presetItem["service"])
        rowList.append(rowItem)
    return {levelPath: rowList}


## What a tier of an owner resolves to, as the shell's AgentsToolsPresetChosen chose it: --manager-preset-tiers answers the value and how for each tier, so the console keeps no second implementation of the fallback.
def tierResolved(ownerRows, ownerRow, tierName):
    return (ownerRow.get("tierChosen") or {}).get(tierName) or ("", "nothing is set")


## The form of a value of the kind `tier`, which Scope Settings (.local) offers as a registered kind: what the operation says the key takes, `<presets>/<efforts>`, as the choices of the presets and of the efforts.
def scopeTierForm(heldRow, takesText):
    presetList, slashText, effortList = takesText.partition("/")
    if not slashText:
        return None
    return {"kind": "tier", "choices": [(partText, partText) for partText in presetList.split(",") if partText], "efforts": [partText for partText in effortList.split(",") if partText], "range": None}


globals().setdefault("SCOPE_KIND_FORMS", {})["tier"] = scopeTierForm


def tierSlotText(ownerRows, ownerRow, tierName):
    valueText, howText = tierResolved(ownerRows, ownerRow, tierName)
    if howText == "set":
        return valueText
    return "unset (%s: %s)" % (howText, valueText) if valueText else "unset (nothing is set)"


def parseTierRows(readKey, levelPath, printedText):
    rowList = []
    for printedLine in printedText.split("\n"):
        rowFields = printedLine.split("\t")
        if rowFields[0] != "tier" or len(rowFields) < 1 + len(SCOPE_FIELDS) + len(TIER_FIELDS):
            continue
        scopeItem = dict(zip(SCOPE_FIELDS, rowFields[1:1 + len(SCOPE_FIELDS)]))
        tierList = dict(zip(TIER_FIELDS, rowFields[1 + len(SCOPE_FIELDS):1 + len(SCOPE_FIELDS) + len(TIER_FIELDS)]))
        ## the six fields after them are what the shell's AgentsToolsPresetChosenLine answered for low, normal and high
        chosenFields = rowFields[1 + len(SCOPE_FIELDS) + len(TIER_FIELDS):]
        chosenItem = {}
        for tierAt, tierName in enumerate(TIER_FIELDS):
            valueText = chosenFields[2 * tierAt] if len(chosenFields) > 2 * tierAt else "-"
            howText = chosenFields[2 * tierAt + 1] if len(chosenFields) > 2 * tierAt + 1 else ""
            chosenItem[tierName] = (absent(valueText), unspaced(howText) or "nothing is set")
        rowItem = newRow(scopeItem["id"], unspaced(scopeItem["label"]), "tier", True, rowFields)
        rowItem["scope"] = scopeItem
        rowItem["tiers"] = tierList
        rowItem["tierChosen"] = chosenItem
        rowList.append(rowItem)
    heldRow = {levelPath: rowList}
    for rowItem in rowList:
        ## the rows of an owner are its three tiers alone, each with what it resolves to: nothing else of its scope belongs here
        rowItem["tail"] = absent(rowItem["tiers"]["normal"]) or ("inherits: " + (tierResolved(rowList, rowItem, "normal")[0] or "-"))
        slotList = []
        for slotKey, tierName, labelText in TIER_KEYS:
            slotItem = newRow(tierName, labelText, "tier-slot", False)
            slotItem["tierSlot"] = {"key": slotKey, "tier": tierName, "owner": rowItem, "text": tierSlotText(rowList, rowItem, tierName), "own": absent(rowItem["tiers"][tierName]), "value": tierResolved(rowList, rowItem, tierName)[0]}
            slotItem["tail"] = tierSlotText(rowList, rowItem, tierName)
            slotList.append(slotItem)
        heldRow[levelPath + "/" + rowItem["id"]] = slotList
    return heldRow


## What the operation of the presets printed, for the level of the feature itself: it holds the two folders, and their rows are those of their own levels.
def parseCliPresetsRows(readKey, levelPath, printedText):
    heldRow = {levelPath: []}
    heldRow.update(parsePresetRows(readKey, pluginLevel("presets"), printedText))
    return heldRow


ROW_FORMS["presets"] = {"parse": parsePresetRows}
ROW_FORMS["tiers"] = {"parse": parseTierRows}
ROW_FORMS["clipresets"] = {"parse": parseCliPresetsRows}


def compactTable(viewState, headTexts, cellRows, kindList, widthCells):
    headLines, blockList = paneTable(headTexts, cellRows, max(10, widthCells - 1), None, viewState.wrap, kindList, "  ")
    return headLines + [lineText for blockLines in blockList for lineText in blockLines]


## The feature as the left pane shows it: the presets and the assigned tiers, two compact tables one under the other.
def cliPresetsSummary(viewState, pathList, rowItem, formName):
    presetList = viewState.rows.get(pluginLevel("presets"))
    tierList = viewState.rows.get(pluginLevel("tiers"))
    if presetList is None or tierList is None:
        return None
    heldRow = [entryItem["preset"] for entryItem in presetList if entryItem.get("preset")]
    assignedOwners = [entryItem for entryItem in tierList if entryItem.get("tiers") and (any(absent(valueText) for valueText in entryItem["tiers"].values()) or entryItem["scope"]["id"] == "agents:magic-team")]
    lineList = headingLines("CLI Service Presets")
    lineList += compactTable(viewState, ("PRESET", "CLI SERVICE", "MODEL", "EFFORT", "USED BY"), [[entryItem["name"], absent(entryItem["service"]) or "-", absent(entryItem["model"]) or "-", absent(entryItem["effort"]) or "-", unspaced(absent(entryItem["used"])).replace("preset-", "") or "-"] for entryItem in heldRow], ("key", "enum", "text", "enum", "text"), viewState.viewWidth) if heldRow else [looked("No preset is set up yet. n adds one.", BOLD)]
    lineList += headingLines("Member Tier Assignments")
    lineList += compactTable(viewState, ("MEMBER", "DEFAULT", "HIGH", "LOW"), [[unspaced(entryItem["scope"]["label"]), absent(entryItem["tiers"]["normal"]) or "-", absent(entryItem["tiers"]["high"]) or "-", absent(entryItem["tiers"]["low"]) or "-"] for entryItem in assignedOwners], ("key", "text", "text", "text"), viewState.viewWidth) if assignedOwners else [looked("No tier is assigned. a assigns one.", BOLD)]
    otherNames = len([entryItem for entryItem in tierList if entryItem.get("tiers")]) - len(assignedOwners)
    if otherNames > 0:
        lineList.append("%d more member%s the defaults." % (otherNames, " uses" if otherNames == 1 else "s use"))
    return lineList


## The presets as one table: the preset, what it extends, the CLI service it comes to, its model or macro, its effort and by whom it is used.
def presetsSummary(viewState, pathList, rowItem, formName):
    rowList = viewState.rows.get(levelKey(pathList))
    if rowList is None:
        return None
    presetList = [heldRow["preset"] for heldRow in rowList if heldRow.get("preset")]
    if not presetList:
        return [looked("No preset is set up in this workspace. n adds one.", BOLD)]
    return tableSummaryLines(viewState, ("PRESET", "EXTENDS", "CLI SERVICE", "MODEL", "EFFORT", "USED BY"),
                             [[entryItem["name"], absent(entryItem["extends"]) or "-", absent(entryItem["service"]) or "-", absent(entryItem["model"]) or "-", absent(entryItem["effort"]) or "-",
                               unspaced(absent(entryItem["used"])).replace("preset-", "") or "-"] for entryItem in presetList],
                             ("key", "key", "enum", "text", "enum", "text"))


def tierSlotsSummary(viewState, pathList, rowItem, formName):
    rowList = viewState.rows.get(levelKey(pathList))
    if not rowList:
        return None
    return compactTable(viewState, ("TIER", "SET HERE", "IN EFFECT"), [[entryItem["label"], entryItem["tierSlot"]["own"] or "unset", entryItem["tierSlot"]["value"] or "-"] for entryItem in rowList if entryItem.get("tierSlot")],
                        ("key", "text", "text"), viewState.viewWidth)


def tierSlotFocus(viewState, rowItem):
    slotItem = rowItem.get("tierSlot")
    return None if slotItem is None else [looked(rowItem["label"], BOLD)] + factLines([("set here", slotItem["own"] or "unset"), ("in effect", slotItem["value"] or "nothing is set"), ("enter", "opens the preset and the effort")], viewState.viewWidth)


def tiersSummary(viewState, pathList, rowItem, formName):
    rowList = viewState.rows.get(levelKey(pathList))
    if rowList is None:
        return None
    ownerRows = [entryItem for entryItem in rowList if entryItem.get("tiers")]
    if not ownerRows:
        return [looked("No tier is assigned. a assigns one.", BOLD)]
    return tableSummaryLines(viewState, ("MEMBER", "SET HERE (NORMAL)", "IN EFFECT (NORMAL)"),
                             [[unspaced(entryItem["scope"]["label"]), absent(entryItem["tiers"]["normal"]) or "unset", tierResolved(rowList, entryItem, "normal")[0] or "-"] for entryItem in ownerRows], ("key", "text", "text"))


## ---- a preset made ----

## The three forms are three wizards, alike in shape and separate in what they ask: the service form, the universal form and the extension form. A new preset is made by choosing one of them, and nothing here offers a service beside an extension.
CLI_FORM_WIZARDS = {"service": "cli-service", "universal": "cli-service-universal", "extend": "cli-service-extend", "local": "cli-service-local"}
CLI_FORMS = (("service", "a service preset: one of the services, with its key"),
             ("universal", "a universal preset: any server that speaks the same wire, by URL"),
             ("extend", "an extending preset: takes the service and the key of a preset that is there"),
             ("local", "a local preset: its model is one of the local models installed on this machine"))


## The form a preset belongs to, from what its row holds: one that extends, the universal one (the `standard-v1` service, which the universal form writes), or a service of its own.
def presetForm(rowItem):
    presetItem = rowItem.get("preset") if rowItem else None
    if presetItem is None:
        return "service"
    if absent(presetItem.get("extends")):
        return "extend"
    if presetItem.get("service") == "standard-v1":
        return "universal"
    if presetItem.get("service") == "local":
        return "local"
    return "service"


DIALOGS["preset-form"] = {"title": "New preset", "feeds": "presetform", "first": "form",
                          "controls": ({"name": "about", "kind": "text"},
                                       {"name": "form", "kind": "radios", "label": "The form"}),
                          "buttons": (("ok", "Next"), ("cancel", "Cancel"))}


def askPresetNew(viewState, rowItem):
    viewState.answer = None
    openDialog(viewState, "preset-form", {"about": {"lines": ["Each form is set up on its own pages and asks only what its own kind needs.",
                                                         "A service preset: one of the services this release carries, and its key.",
                                                         "A universal preset: any server by URL, and the key its wire reads.",
                                                         "An extending preset: a preset that is there, and its model and effort; its key is inherited."]},
                                     "form": {"options": list(CLI_FORMS), "value": "service"}},
               {"viewKey": viewKeyOf(viewState)}, "New preset")
    return ""


## The forms that are no wizard of this part: a form name to the function that opens it. A part that knows a service of its own (the local AI) registers its form here and names it in CLI_FORMS.
CLI_FORM_OPENERS = {}


## A form a part adds to the choices of a new preset: its name, the words that offer it and the function that opens it; a name the choices already hold is the same choice, its words and opener taken from the part, so one form is offered once, where it stands in the order.
def registerCliForm(itemName, labelText, openerFunction):
    global CLI_FORMS
    if any(heldRow[0] == itemName for heldRow in CLI_FORMS):
        CLI_FORMS = tuple(((itemName, labelText) if heldRow[0] == itemName else heldRow) for heldRow in CLI_FORMS)
    else:
        CLI_FORMS = CLI_FORMS + ((itemName, labelText),)
    CLI_FORM_OPENERS[itemName] = openerFunction


def submitPresetForm(viewState, dialogBox, buttonName):
    formName = dialogValue(dialogBox, "form")
    closeDialog(viewState)
    if formName in CLI_FORM_OPENERS:
        return CLI_FORM_OPENERS[formName](viewState)
    return startWizard(viewState, CLI_FORM_WIZARDS.get(formName, "cli-service"), None)


ACTION_HANDLERS["presetnew"] = askPresetNew
ACTION_FITS["presetnew"] = lambda viewState, rowItem: True
ACTION_REFUSALS["presetnew"] = lambda viewState, rowItem: ""
DIALOG_HANDLERS["preset-form"] = submitPresetForm


## ---- the tasks: use a preset for a member, assign a tier ----

DIALOGS["tier-who"] = {"title": "Assign a tier", "feeds": "tierwho", "first": "who",
                       "controls": ({"name": "about", "kind": "text"},
                                    {"name": "who", "kind": "radios", "label": "For"},
                                    {"name": "tier", "kind": "radios", "label": "Tier"}),
                       "buttons": (("ok", "Next"), ("cancel", "Cancel"))}


## Assign a tier, or use the preset selected for a member: who it is for and which tier come first; then the preset and the effort, the selectors of the tier in Scope Settings, saved as one value `<preset>[:<effort>]` in the scope of the member by --manager-scope-set.
def askTierWho(viewState, rowItem):
    ownerRows = [entryItem for entryItem in viewState.rows.get(pluginLevel("tiers")) or () if entryItem.get("tiers")]
    if not ownerRows:
        return "The members are not listed yet."
    presetItem = rowItem["preset"]["name"] if rowItem and rowItem.get("preset") else ""
    viewState.answer = None
    openDialog(viewState, "tier-who", {"about": {"lines": [("preset", presetItem)] if presetItem else ["Which member, and which tier. The preset and the effort are chosen next."]},
                                   "who": {"options": [(entryItem["scope"]["id"], unspaced(entryItem["scope"]["label"])) for entryItem in ownerRows], "value": ownerRows[0]["scope"]["id"]},
                                   "tier": {"options": [(slotKey, labelText) for slotKey, tierName, labelText in TIER_KEYS], "value": "SPAWN_TIER_NORMAL"}},
               {"viewKey": viewKeyOf(viewState), "preset": presetItem}, "Assign a tier" if not presetItem else "Use %s for" % presetItem)
    return ""


def submitTierWho(viewState, dialogBox, buttonName):
    ownerRows = [entryItem for entryItem in viewState.rows.get(pluginLevel("tiers")) or () if entryItem.get("tiers")]
    whoId, slotKey = dialogValue(dialogBox, "who"), dialogValue(dialogBox, "tier")
    ownerRow = next((entryItem for entryItem in ownerRows if entryItem["scope"]["id"] == whoId), None)
    if ownerRow is None:
        return "nothing is asked: no one is chosen"
    tierName = next((itemName for tierKey, itemName, labelText in TIER_KEYS if tierKey == slotKey), "normal")
    nowText = absent(ownerRow["tiers"][tierName])
    presetItem = dialogBox["about"].get("preset") or ""
    if presetItem and nowText.partition(":")[0] != presetItem:
        nowText = presetItem
    nameList = [heldRow["preset"]["name"] for heldRow in viewState.rows.get(pluginLevel("presets")) or () if heldRow.get("preset")]
    closeDialog(viewState)
    return askScopeDeclared(viewState, slotKey, nowText, whoId, unspaced(ownerRow["scope"]["label"]),
                            {"kind": "tier", "choices": [(itemName, itemName) for itemName in nameList], "efforts": ["low", "normal", "high"], "range": None})


ACTION_HANDLERS["tierassign"] = askTierWho
ACTION_FITS["tierassign"] = lambda viewState, rowItem: True
ACTION_REFUSALS["tierassign"] = lambda viewState, rowItem: ""
ACTION_HANDLERS["tieruse"] = askTierWho
ACTION_FITS["tieruse"] = lambda viewState, rowItem: bool(rowItem and rowItem.get("preset"))
ACTION_REFUSALS["tieruse"] = lambda viewState, rowItem: "select a preset first"
DIALOG_HANDLERS["tier-who"] = submitTierWho


## ---- a preset deleted ----

## Deleting a preset that nothing uses asks for the word, as a kill does; one that a preset extends or a tier names offers instead to switch those users to another preset of the others, and, declined, the delete refuses naming them, as the operation does. The switch rewrites those scopes then deletes, in one operation, --manager-preset-delete.
DIALOGS["preset-delete"] = {"title": "Delete", "feeds": "presetdelete",
                            "controls": ({"name": "about", "kind": "text"},
                                          {"name": "word", "kind": "input", "label": "Type %s to delete" % KILL_WORD, "exactly": KILL_WORD,
                                           "required": "nothing is deleted: the word typed is not %s" % KILL_WORD}),
                            "buttons": (("ok", "Delete"), ("cancel", "Cancel"))}
DIALOGS["preset-switch"] = {"title": "Switch and delete", "feeds": "presetdelete", "first": "switch",
                            "controls": ({"name": "about", "kind": "text"},
                                          {"name": "switch", "kind": "radios", "label": "Switch them to"}),
                            "buttons": (("ok", "Switch and delete"), ("cancel", "Cancel"))}


def askPresetDelete(viewState, rowItem):
    presetItem = rowItem.get("preset") if rowItem else None
    if presetItem is None:
        return "select a preset first"
    itemName = presetItem["name"]
    usedText = unspaced(absent(presetItem["used"])).replace("preset-", "")
    otherNames = [heldRow["preset"]["name"] for heldRow in viewState.rows.get(pluginLevel("presets")) or () if heldRow.get("preset") and heldRow["preset"]["name"] != itemName]
    viewState.answer = None
    if usedText and otherNames:
        openDialog(viewState, "preset-switch",
                   {"about": {"lines": [("preset", itemName), ("used by", usedText),
                                        "It is still in use. Choose the preset to switch its users to, then it is deleted; Esc leaves it, and the delete refuses naming them."]},
                    "switch": {"options": [(entryItem, entryItem) for entryItem in otherNames], "value": otherNames[0]}},
                   {"preset": itemName, "used": usedText, "viewKey": viewKeyOf(viewState)}, "Delete: %s" % itemName)
    else:
        openDialog(viewState, "preset-delete",
                   {"about": {"lines": [("preset", itemName), ("used by", usedText or "nothing"),
                                        "The preset is deleted: its block, the preset-<name> scope, is removed."]},
                    "word": {"value": ""}},
                   {"preset": itemName, "viewKey": viewKeyOf(viewState)}, "Delete: %s" % itemName)
    return ""


def submitPresetDelete(viewState, dialogBox, buttonName):
    aboutBox = dialogBox["about"]
    askCall(viewState, "scope", "delete/%s" % aboutBox["preset"], ["--manager-preset-delete", aboutBox["preset"]], None,
            {"viewKey": aboutBox["viewKey"], "says": "deleted %s" % aboutBox["preset"]})
    viewState.notice = "deletion asked of the tooling: %s" % aboutBox["preset"]
    viewState.noticeOf = None
    return None


def submitPresetSwitch(viewState, dialogBox, buttonName):
    aboutBox = dialogBox["about"]
    chosenItem = dialogValue(dialogBox, "switch")
    askCall(viewState, "scope", "delete/%s" % aboutBox["preset"], ["--manager-preset-delete", aboutBox["preset"], "--switch", chosenItem], None,
            {"viewKey": aboutBox["viewKey"], "says": "deleted %s, its users switched to %s" % (aboutBox["preset"], chosenItem)})
    viewState.notice = "switch and delete asked of the tooling: %s" % aboutBox["preset"]
    viewState.noticeOf = None
    return None


ACTION_HANDLERS["presetdelete"] = askPresetDelete
ACTION_FITS["presetdelete"] = lambda viewState, rowItem: bool(rowItem and rowItem.get("preset"))
ACTION_REFUSALS["presetdelete"] = lambda viewState, rowItem: "select a preset first"
DIALOG_HANDLERS["preset-delete"] = submitPresetDelete
DIALOG_HANDLERS["preset-switch"] = submitPresetSwitch


## The tasks on the feature itself, the row of it selected in the Configuration or the folder of it opened: they are those of the presets and of the tiers, with no row of theirs selected.
def cliHere(viewState, rowItem):
    levelPath = levelKey(viewState.path)
    return levelPath == pluginLevel("clipresets") or (levelPath == pluginLevel("configuration") and bool(rowItem) and rowItem["id"] == "clipresets")


ACTION_HANDLERS["clinew"] = askPresetNew
ACTION_FITS["clinew"] = cliHere
ACTION_REFUSALS["clinew"] = lambda viewState, rowItem: "it is a task of the CLI presets"
ACTION_HANDLERS["cliassign"] = lambda viewState, rowItem: askTierWho(viewState, None)
ACTION_FITS["cliassign"] = cliHere
ACTION_REFUSALS["cliassign"] = lambda viewState, rowItem: "it is a task of the CLI presets"


def askTierSlot(viewState, rowItem):
    slotItem = rowItem.get("tierSlot") if rowItem else None
    if slotItem is None:
        return ""
    ownerRow = slotItem["owner"]
    nameList = [heldRow["preset"]["name"] for heldRow in viewState.rows.get(pluginLevel("presets")) or () if heldRow.get("preset")]
    return askScopeDeclared(viewState, slotItem["key"], absent(ownerRow["tiers"][slotItem["tier"]]), ownerRow["scope"]["id"], unspaced(ownerRow["scope"]["label"]),
                            {"kind": "tier", "choices": [(itemName, itemName) for itemName in nameList], "efforts": ["low", "normal", "high"], "range": None})


ACTION_HANDLERS["tierslot"] = askTierSlot
ACTION_FITS["tierslot"] = lambda viewState, rowItem: bool(rowItem and rowItem.get("tierSlot"))
ACTION_REFUSALS["tierslot"] = lambda viewState, rowItem: "select a tier"


## Edit the preset selected: Enter and `e` come here, and the form of the preset's own kind opens on it, never a choice of which preset and never what an edit cannot change, since the wizard is told the preset it is on in its context.
def askCliConfigure(viewState, rowItem):
    return startWizard(viewState, CLI_FORM_WIZARDS[presetForm(rowItem)], {"preset": rowItem["preset"]["name"]} if rowItem and rowItem.get("preset") else None)


ACTION_HANDLERS["cliconfigure"] = askCliConfigure
ACTION_FITS["cliconfigure"] = lambda viewState, rowItem: True
ACTION_REFUSALS["cliconfigure"] = lambda viewState, rowItem: ""


## ---- the plugins ----

registerPlugin({
    "name": "clipresets",
    "apps": ("agents", "local", "source", "deploy", "remote"),
    "mount": "configuration",
    "root": {"id": "clipresets", "label": "CLI Presets and Tiers"},
    "summaries": {"clipresets": {"lines": "cliPresetsSummary"}},
    "reads": {
        ## The presets, and with them the tiers, for the summary: read as the other levels are, on entering it and when it is asked for.
        "list:clipresets": {"operation": ["--manager-preset-list"], "rows": "clipresets", "once": True, "also": ("list:@tiers",)},
    },
    "commands": (
        {"name": "clinew", "keys": ("n",), "menu": ("view", 3), "label": "~N~ew preset", "status": "New", "window": "list",
         "views": ("clipresets", "@configuration"), "for": "a preset", "on": ("clipresets:section", "@configuration:section"), "only": True, "says": "new", "does": ("action", "clinew")},
        {"name": "cliassign", "keys": ("a",), "menu": ("view", 3), "label": "~A~ssign a tier", "status": "Assign", "window": "list",
         "views": ("clipresets", "@configuration"), "for": "a tier", "on": ("clipresets:section", "@configuration:section"), "only": True, "says": "assign", "does": ("action", "cliassign"), "calls": ("scope-set",)},
    ),
})

registerPlugin({
    "name": "presets",
    "apps": ("agents", "local", "source", "deploy", "remote"),
    "mount": "clipresets",
    "root": {"id": "presets", "label": "CLI Service Presets"},
    "focus": {"presets/*": "scopeKeyFocus"},
    "summaries": {"presets": {"lines": "presetsSummary"}, "presets/*": {"lines": "scopeKeysSummary"}},
    "reads": {
        "list:presets": {"operation": ["--manager-preset-list"], "rows": "presets", "once": True, "also": ("list:@tiers",)},
        "list:presets/*": {"operation": ["--manager-scope-read", "{level}"], "rows": "scope-keys", "once": True},
    },
    "commands": (
        {"name": "presetsedit", "keys": ("ENTER",), "menu": ("view", 3), "label": "~E~dit the variable", "status": "Edit", "window": "list",
         "views": ("presets/*",), "for": "a variable", "on": ("presets/*:scope-key",), "only": True, "enters": True, "says": "edit", "does": ("action", "scopeedit"), "calls": ("scope-set",)},
        {"name": "presetsunset", "keys": ("d",), "menu": ("view", 3), "label": "~D~elete the variable", "status": "Delete", "window": "list",
         "views": ("presets/*",), "for": "a variable", "on": ("presets/*:scope-key",), "only": True, "says": "delete", "does": ("action", "scopeunset"), "calls": ("scope-unset",)},
        {"name": "presetnew", "keys": ("n",), "menu": ("view", 3), "label": "~N~ew preset", "status": "New", "window": "list",
         "views": ("presets",), "for": "a preset", "on": ("presets:preset", "presets:up"), "only": True, "says": "new", "does": ("action", "presetnew")},
        {"name": "presetconfigure", "keys": ("e",), "menu": ("view", 3), "label": "~E~dit the preset", "status": "Edit", "window": "list",
         "views": ("presets",), "for": "a preset", "on": ("presets:preset",), "only": True, "says": "edit", "does": ("action", "cliconfigure")},
        {"name": "presetuse", "keys": ("f",), "menu": ("view", 3), "label": "Use the preset ~f~or a member", "status": "Use", "window": "list",
         "views": ("presets",), "for": "a preset", "on": ("presets:preset",), "only": True, "says": "use", "does": ("action", "tieruse"), "calls": ("scope-set",)},
        {"name": "presetdelete", "keys": ("D",), "menu": ("view", 3), "label": "~D~elete the preset", "status": "Delete", "window": "list",
         "views": ("presets",), "for": "a preset", "on": ("presets:preset",), "only": True, "says": "delete", "does": ("action", "presetdelete"), "calls": ("preset-delete",)},
    ),
})

registerPlugin({
    "name": "tiers",
    "apps": ("agents", "local", "source", "deploy", "remote"),
    "mount": "clipresets",
    "root": {"id": "tiers", "label": "Member Tier Assignments"},
    "focus": {"tiers/*": "tierSlotFocus"},
    "summaries": {"tiers": {"lines": "tiersSummary"}, "tiers/*": {"lines": "tierSlotsSummary"}},
    "reads": {
        "list:tiers": {"operation": ["--manager-preset-tiers"], "rows": "tiers", "once": True, "also": ("list:@presets",)},
    },
    "commands": (
        {"name": "tierslot", "keys": ("ENTER", "a"), "menu": ("view", 3), "label": "~A~ssign the tier", "status": "Assign", "window": "list",
         "views": ("tiers/*",), "for": "a tier", "on": ("tiers/*:tier-slot",), "only": True, "enters": True, "says": "assign", "does": ("action", "tierslot"), "calls": ("scope-set",)},
        {"name": "tierassign", "keys": ("a",), "menu": ("view", 3), "label": "~A~ssign a tier", "status": "Assign", "window": "list",
         "views": ("tiers",), "for": "a tier", "on": ("tiers:tier", "tiers:up"), "only": True, "says": "assign", "does": ("action", "tierassign"), "calls": ("scope-set",)},
    ),
})
