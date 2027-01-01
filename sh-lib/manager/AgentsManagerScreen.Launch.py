## AgentsManagerScreen.Launch.py -- `Launchpad`: the starts the team can be given by hand, one form for each kind, and the routines it can start.
## A section of Magic-Team of its own, the third in the team's list (Pending Questions, Activity, **Launchpad**, Team Members, Team Data, Routines), at the level `magic-team/launch`. The starts that are not a routine's are the Dispatcher's `--manager-spawn-member --kind coworking|standalone|work-duty|free` (AgentsTools.ManagerSpawn.decl.include); the screen draws their forms and sends what was typed, and decides nothing of what a kind needs beyond asking for it. A routine is started as it was: its row, Enter.

## The starts of the rows ahead of the routines: the row, what it shows as, the kind the operation takes, what its dialog says and what its goal or prompt is called there; a free prompt takes a member for now, since the operation has no start without one.
PAD_STARTS = (
    ("coworking", "Start Coworking Session...", "Members working together in one session, started with the same goal.",
     "Session Goal", "members"),
    ("standalone", "Start Standalone Session...", "One member, alone, in the standalone routine, with the goal as its task.",
     "Session Goal", "who"),
    ("work-duty", "Start Work-Duty Session...", "The duty session of one member, by its duty routine: one such session at a time for a member.",
     "Comments/Scope", "who"),
    ("routine", "Start Routine Session...", "A routine of the team, chosen here; its next page asks the members its entries take and its other fields.",
     "Comments/Scope", "routine"),
    ("free", "Free Prompt...", "A prompt to one member, or to none, with no routine: only the floor of the member loads, no instruction of a session kind.",
     "Prompt", "who"),
)
PAD_NAMES = tuple(padNameHeld[0] for padNameHeld in PAD_STARTS)
## A free prompt may be to no member at all: the first choice of its list, a plain agent with the tools of the workspace.
FREE_NO_MEMBER = ("", "none: a plain agent with our tools, no team member")
CALLS["start-agent"] = ["--manager-spawn-agent"]


## The routines of the Launchpad's list that can be started from here, as the rows the list gave; None while the list is being read.
def routineRowsOf(listedState):
    listedRows = listedState.rows.get(pluginLevel("launch"))
    if listedRows is None:
        return []
    return [listedOne for listedOne in listedRows if listedOne.get("routine") and (listedOne["routine"]["start"] == "startable" or routineAsksMembers(listedOne["routine"]))]


## The same as the options of a list: the selector of each.
def routineOptions(optionsState):
    if pluginLevel("launch") not in optionsState.rows:
        return None
    return [(optionsOne["routine"]["selector"], optionsOne["routine"]["selector"]) for optionsOne in routineRowsOf(optionsState)]


## The dialog of one kind of start: the facts of the kind, who runs it (boxes for several, a list for one), what it is to work on and the name of the session; the goal of a start with a goal and the prompt of a free one may not be empty, a duty may have neither.
def padDialog(dialogKind, dialogLabel, goalLabel, whoKind):
    if dialogKind == "routine":
        ## the first page of a routine's start: the routine is chosen here, and the page after it (the form of its slots, or its members, task and name) is the routine's own
        return {"title": dialogLabel.rstrip("."), "feeds": "start", "reads": ("list:launch",), "first": "routine",
                "controls": ({"name": "about", "kind": "text"},
                             {"name": "routine", "kind": "list", "label": "Routine", "required": "nothing is started: no routine is chosen"}),
                "buttons": (("next", "Next"), ("cancel", "Cancel"))}
    dialogWho = ({"name": "members", "kind": "checks", "label": "Members",
            "empty": "the members are being read",
            "required": "no member is checked: check one at least, with Space"} if whoKind == "members" else
           {"name": "who", "kind": "list", "label": "Member"})
    dialogText = {"name": "prompt" if dialogKind == "free" else "goal", "kind": "area", "label": goalLabel}
    if dialogKind != "work-duty":
        dialogText["required"] = "nothing is started: the %s is empty" % ("prompt" if dialogKind == "free" else "goal")
    return {"title": dialogLabel.rstrip("."), "feeds": "start", "reads": ("list:team",), "first": dialogText["name"],
            "controls": ({"name": "about", "kind": "text"}, dialogWho, dialogText,
                         {"name": "name", "kind": "input", "label": "Name of the session, or none"}),
            "buttons": (("start", "Start"), ("cancel", "Cancel"))}


for padKind, padLabel, padSays, padGoal, padWho in PAD_STARTS:
    DIALOGS["pad-" + padKind] = padDialog(padKind, padLabel, padGoal, padWho)


## Enter on a start of the Launchpad: the dialog of its kind opens, the members offered once the list of the team was read.
def askPad(askState, askRow):
    askHeld = next((askOne for askOne in PAD_STARTS if askRow and askOne[0] == askRow["id"]), None)
    if askHeld is None:
        return ""
    askState.answer = None
    askKind, askLabel, askSays, askGoal, whoKind = askHeld
    askOptions = memberOptions(askState)
    if askKind == "free" and askOptions is not None:
        askOptions = [FREE_NO_MEMBER] + askOptions
    askFill = {"about": {"lines": [askSays, "No secret belongs in it: a goal shows on the command line of the CLI." if askKind != "free" else
                                "No secret belongs in it: a brief shows on the command line of the CLI."]}}
    if askKind == "routine":
        askFill = {"about": {"lines": [askSays]}, "routine": {"options": [SLOT_CHOOSE_FIRST] + (routineOptions(askState) or []), "value": ""}}
        openDialog(askState, "pad-routine", askFill, {"padKind": askKind, "viewKey": viewKeyOf(askState), "filled": routineOptions(askState) is not None}, askLabel.rstrip("."))
        return ""
    askFill["members" if whoKind == "members" else "who"] = {"options": askOptions or []}
    openDialog(askState, "pad-" + askKind, askFill, {"padKind": askKind, "viewKey": viewKeyOf(askState), "filled": askOptions is not None}, askLabel.rstrip("."))
    return ""


## The members of the list of the team into the dialog of a start, once it was read.
def fillPad(fillState, fillDialog):
    if fillDialog["about"]["padKind"] == "free":
        freeOptions = memberOptions(fillState)
        if not fillDialog["about"]["filled"] and freeOptions is not None:
            fillDialog["about"]["filled"] = True
            fillControl = dialogControl(fillDialog, "who")
            fillControl["options"] = [FREE_NO_MEMBER] + list(freeOptions)
            fillControl["value"], fillControl["at"] = "", 0
        return
    if fillDialog["about"]["padKind"] == "routine":
        fillOptions = routineOptions(fillState)
        if not fillDialog["about"]["filled"] and fillOptions is not None:
            fillDialog["about"]["filled"] = True
            dialogControl(fillDialog, "routine")["options"] = [SLOT_CHOOSE_FIRST] + fillOptions
        return
    fillOptions = memberOptions(fillState)
    if fillDialog["about"]["filled"] or fillOptions is None:
        return
    fillDialog["about"]["filled"] = True
    fillControl = dialogControl(fillDialog, "members") or dialogControl(fillDialog, "who")
    fillControl["options"] = list(fillOptions)
    if not fillOptions and fillControl["kind"] == "checks":
        fillControl["empty"] = "no member can be started from here"
    if fillControl["kind"] == "list" and fillOptions and not fillControl["value"]:
        fillControl["value"] = fillOptions[0][0]
        fillControl["at"] = 0


## Start in the dialog of a kind: the operation is asked once, with the member (the first checked, the others after `--also`), the kind, the goal (a free prompt's text goes on the standard input and never to the command line) and the name left or typed.
def submitPad(submitState, submitDialog, submitButton):
    submitKind = submitDialog["about"]["padKind"]
    if submitKind == "routine":
        submitChosen = dialogValue(submitDialog, "routine")
        submitRow = next((submitOne for submitOne in routineRowsOf(submitState) if submitOne["routine"]["selector"] == submitChosen), None)
        if submitRow is None:
            return "no routine is chosen"
        ## this page closes and the routine's own start opens in its place (a dialog opened while another is open would wait behind it)
        closeDialog(submitState)
        return askLaunch(submitState, submitRow) or None
    submitName = dialogValue(submitDialog, "name").strip()
    submitOptions = (dialogControl(submitDialog, "members") or {}).get("options", [])
    submitMembers = [submitOne for submitOne, submitLabel in submitOptions if submitOne in dialogValue(submitDialog, "members")] if submitKind == "coworking" else [dialogValue(submitDialog, "who")]
    if submitKind == "free" and not submitMembers[0]:
        ## no member: the bare agent, through its own operation; the prompt on its standard input; no session, so no name
        submitTyped = (dialogValue(submitDialog, "prompt") or "").strip()
        askCall(submitState, "start-agent", "agent", callWords("start-agent"), submitTyped + "\n", {"viewKey": submitDialog["about"]["viewKey"]})
        submitState.notice = "start asked of the tooling: a plain agent"
        submitState.noticeOf = None
        return None
    if not submitMembers or not submitMembers[0]:
        return "no member is chosen"
    submitWords = callWords("start", submitMembers[0], submitName) + ["--kind", submitKind]
    if len(submitMembers) > 1:
        submitWords.extend(["--also", ",".join(submitMembers[1:])])
    submitTyped = (dialogValue(submitDialog, "prompt" if submitKind == "free" else "goal") or "").strip()
    if submitKind != "free" and submitTyped:
        submitWords.extend(["--goal", submitTyped])
    askCall(submitState, "start", submitMembers[0], submitWords, submitTyped + "\n" if submitKind == "free" else None, {"viewKey": submitDialog["about"]["viewKey"]})
    submitState.notice = "start asked of the tooling: %s, %s" % (submitKind, ", ".join(submitMembers))
    submitState.noticeOf = None
    return None


for padKind in PAD_NAMES:
    DIALOG_HANDLERS["pad-" + padKind] = submitPad
    DIALOG_FILLS["pad-" + padKind] = fillPad
ACTION_HANDLERS["pad"] = askPad


## The row selected in `Launchpad` for the left pane: what its kind of start is, or the routine.
def launchpadFocus(focusState, focusRow):
    focusHeld = next((focusOne for focusOne in PAD_STARTS if focusOne[0] == focusRow["id"]), None) if focusRow["kind"] == "pad" else None
    if focusHeld is not None:
        focusLines = []
        for focusText in (focusHeld[2], "Enter opens its dialog: who runs it, the %s, the name of the session." % focusHeld[3].lower().replace(", or none", "")):
            focusLines.extend(wrapToCells(focusText, max(10, focusState.viewWidth - 1)))
        return focusLines
    return launchFocus(focusState, focusRow)


registerPlugin({
    "name": "launch",
    "apps": ("agents",),
    "mount": "magic-team",
    "root": {"id": "launch", "label": "Launchpad", "go": "~L~aunchpad", "group": "team", "spaceAfter": True},
    ## The rows a level always holds, ahead of the rows its operation gives: a start of each kind that is no routine's.
    "rows": {"launch": tuple((padRowKind, padRowLabel, "pad", False) for padRowKind, padRowLabel, padRowSays, padRowGoal, padRowWho in PAD_STARTS)},
    "summaries": {"launch": {"lines": "routinesSummary"}},
    "focus": {"launch": "launchpadFocus"},
    "derived": {},
    "reads": {
        ## The routines the members carry, from the frontmatter alone: the fast list; the full list asks the validator, the evaluator and the autorun of every routine and takes tens of seconds on a real member set, so the verdicts it adds are asked for the row an operator selects, in the Routines view
        "list:launch": {"operation": ["--manager-routine-list", "--facts-only"], "rows": "routines"},
        ## the members each entry of a routine can take, read when its start is asked for (askRoutineSlots)
        "full:routine-slots": {"operation": ["--manager-routine-slots"], "rows": "routine-slots", "kind": "plan", "demand": True},
    },
    "commands": (
        {"name": "pad", "keys": ("ENTER",), "menu": ("session", 2), "label": "~S~tart a session", "status": "Start", "window": "list",
         "views": ("launch",), "for": "a start of the Launchpad", "on": ("launch:pad",), "only": True, "does": ("action", "pad"), "calls": ("start",)},
    ),
})


## `--manager-routine-slots <selector>` gives the members each entry of the routine's executors and participants can take, by the spawner's own rule: `slot <side> <entry> <choose|all|named|present> <member>...`, and `slot <side> <entry> none` for an entry nothing can fill, then `away <member> vacation` for each of them on vacation; a `<type>-?` (`choose`) is a required select of its candidates with no choice made for the user even where one candidate stands, a `<type>-*` (`all`) is shown, read only, as the members it expands to, and the members chosen go to `--spawn-session` after the routine; the console sorts none of it out, the rows are drawn.
ROUTINE_SLOTS_READ = "full:routine-slots"
PLAN_FORMS["routine-slots"] = formRow("routine-slots", lambda planFormText: planFormText, "reading-dialog")
DIALOGS["routine-slots-wait"] = {"title": "Start the routine", "reads": ("full:{kind}",),
                                 "controls": ({"name": "about", "kind": "text"},),
                                 "buttons": (("cancel", "Cancel"),)}
readingDialogs("routine-slots-wait")


## What `--manager-routine-slots` printed, as slots in the order given: {"side", "entry", "how", "members", "away"}, the last the names of those on vacation. A line of another name, and one too short, is left out.
def parseRoutineSlots(parseText):
    parseSlots = []
    parseAway = set()
    for parsePrinted in parseText.split("\n"):
        parseFields = parsePrinted.split("\t")
        if parseFields[0] == "away" and len(parseFields) >= 3:
            parseAway.add(parseFields[1])
        if parseFields[0] == "slot" and len(parseFields) >= 4:
            parseSlots.append({"side": parseFields[1], "entry": parseFields[2], "how": parseFields[3], "members": [parseMember for parseMember in parseFields[4:] if parseMember], "away": parseAway})
    return parseSlots


## Enter on a routine: its slots are asked of the tooling before any form opens; a dialog waits for them.
def askRoutineSlots(askSlotState, askSlotRow):
    askSlotRoutine = askSlotRow["routine"]
    askSlotState.answer = None
    askSlotState.plans.pop(ROUTINE_SLOTS_READ, None)
    askSlotState.forced.add(ROUTINE_SLOTS_READ)
    openDialog(askSlotState, "routine-slots-wait", {"about": {"lines": ["The members each entry of the routine can take are being read."]}},
               {"routine": askSlotRoutine, "row": askSlotRow, "viewKey": viewKeyOf(askSlotState), "target": {"kind": "routine-slots", "id": askSlotRoutine["selector"], "level": "", "read": ["--manager-routine-slots", askSlotRoutine["selector"]]}},
               "Start the routine")
    return ""


## At every turn while the dialog waits: once the slots have come, it closes and the form of the routine opens in its place (or, where no entry asks a choice, the plain dialogs of the routine); where the read failed it says so and stays for Cancel.
def fillRoutineSlotsWait(waitState, waitDialog):
    waitAbout = waitDialog["about"]
    waitPlan = waitState.plans.get(ROUTINE_SLOTS_READ)
    if waitPlan is None or waitPlan["words"] != readWords(READS[ROUTINE_SLOTS_READ], waitState, {"_operation": waitAbout["target"]["read"]}, False):
        return
    waitState.plans.pop(ROUTINE_SLOTS_READ, None)
    if waitPlan["error"] and not waitPlan["rows"]:
        dialogControl(waitDialog, "about")["lines"] = ["The members of the routine could not be read: %s" % waitPlan["error"]]
        return
    waitSlots = parseRoutineSlots(waitPlan["rows"])
    closeDialog(waitState)
    if not [waitSlot for waitSlot in waitSlots if waitSlot["side"] == "executors" and waitSlot["how"] in ("choose", "none")]:
        ## no choice of a member is asked: the members to check where any may take it, else its task and its name
        waitRoutine = waitAbout["row"]["routine"]
        if routineAsksMembers(waitRoutine):
            waitState.answer = None
            openDialog(waitState, "members", {"about": {"lines": [
                ("routine", waitRoutine["selector"]),
                ("executors", "any member: the ones checked below start it, in one session"),
                ("session", "coworking: members working together in one session" if waitRoutine["session"] == "coworking" else waitRoutine["session"]),
            ]}}, {"routine": waitRoutine, "viewKey": viewKeyOf(waitState)})
        elif waitRoutine["start"] == "startable":
            waitState.answer = None
            openDialog(waitState, "routine", {
                "about": {"lines": [
                    ("routine", waitRoutine["selector"]),
                    ("executors", "%s: it runs as its executors, whoever is at the console" % waitRoutine["executors"]),
                    "With no name the session shows by its id.",
                ]},
                "name": {"value": waitRoutine["name"]},
            }, {"routine": waitRoutine, "viewKey": viewKeyOf(waitState)})
        return
    openRoutineSlotsForm(waitState, waitAbout["row"], waitSlots)


DIALOG_FILLS["routine-slots-wait"] = fillRoutineSlotsWait


## The form of the routine: what each entry takes (the read-only ones as lines), a required select for each `<type>-?`, what the session is to work on, and its name.
def openRoutineSlotsForm(formState, formRow, formSlots):
    formRoutine = formRow["routine"]
    formControls = [{"name": "about", "kind": "text"}]
    formFill = {}
    formLines = [("routine", formRoutine["selector"]),
             ("session", "coworking: members working together in one session" if formRoutine["session"] == "coworking" else formRoutine["session"])]
    formChooses = []
    participantEntries = []
    for formSlot in formSlots:
        if formSlot["side"] == "participants" and formSlot["how"] != "none":
            ## the entry as the routine names it goes to `--participants` (a member, `<type>-*`, `all-present-members`); a `<type>-?` is the member chosen, put in its place
            participantEntries.append(("choose%d" % len(formChooses)) if formSlot["how"] == "choose" else formSlot["entry"])
        formLabel = "%s %s" % (formSlot["side"], formSlot["entry"])
        if formSlot["how"] == "choose":
            ## a `<type>-?` of the executors is named after the routine, one of the participants goes in the one `--participants`: a required select each, none chosen for the user
            formName = "choose%d" % len(formChooses)
            formChooses.append((formName, formSlot))
            formControls.append({"name": formName, "kind": "list", "label": "%s: choose one" % formLabel, "required": "nothing is started: %s asks which member, and none is chosen" % formLabel})
            formFill[formName] = {"options": [SLOT_CHOOSE_FIRST] + [(formMember, formMember + (" (on vacation)" if formMember in formSlot["away"] else "")) for formMember in formSlot["members"]], "value": ""}
        elif formSlot["how"] == "none" and formSlot["side"] != "executors":
            formLines.append((formLabel, "no member can take it, and it is left out of the start"))
        elif formSlot["how"] == "none":
            formLines.append((formLabel, "no member can take it: nothing can be started"))
        elif formSlot["how"] == "all":
            formLines.append((formLabel + " (all)", ", ".join(formSlot["members"])))
        elif formSlot["how"] == "present":
            formLines.append((formLabel, "all the present members: " + ", ".join(formSlot["members"])))
        else:
            formLines.append((formLabel, ", ".join(formSlot["members"])))
    formControls.append({"name": "task", "kind": "input", "label": "Comments/Scope"})
    formControls.append({"name": "name", "kind": "input", "label": "Name of the session, or none"})
    formFill["about"] = {"lines": formLines}
    formFill["name"] = {"value": formRoutine["name"]}
    DIALOGS["routine-slots"] = {"title": "Start the routine", "feeds": "launch", "first": formChooses[0][0] if formChooses else "task",
                                "controls": tuple(formControls), "buttons": (("start", "Start"), ("cancel", "Cancel"))}
    openDialog(formState, "routine-slots", formFill, {"routine": formRoutine, "viewKey": viewKeyOf(formState), "chooses": [formName for formName, formSlot in formChooses], "chooseSides": [formSlot["side"] for formName, formSlot in formChooses],
                                              "participants": participantEntries,
                                              "blocked": [formSlot["entry"] for formSlot in formSlots if formSlot["how"] == "none" and formSlot["side"] == "executors"]})


## Start: only with a member chosen in each select and with no entry that nothing can take; the routine is started through the operation, once, the members chosen coming after the routine in the order of the selects and what was typed as what the session is to work on going on its standard input.
def submitRoutineSlots(startState, startDialog, startButton):
    startAbout = startDialog["about"]
    if startAbout["blocked"]:
        return "%s can be taken by no member: nothing can be started" % ", ".join(startAbout["blocked"])
    startMembers = []
    membersSeen = set()
    chosenBy = {}
    for startName, startSide in zip(startAbout["chooses"], startAbout["chooseSides"]):
        startChosen = dialogValue(startDialog, startName)
        chosenBy[startName] = startChosen
        if startSide == "executors" and startChosen and startChosen not in membersSeen:
            membersSeen.add(startChosen)
            startMembers.append(startChosen)
    startParticipants = []
    participantsSeen = set()
    for startEntry in startAbout["participants"]:
        startEntry = chosenBy.get(startEntry, startEntry)
        if startEntry and startEntry not in participantsSeen:
            participantsSeen.add(startEntry)
            startParticipants.append(startEntry)
    startRoutine = startAbout["routine"]
    startName = dialogValue(startDialog, "name").strip()
    startTask = dialogValue(startDialog, "task").strip()
    askCall(startState, "launch", startRoutine["selector"], callWords("launch", startRoutine["selector"], startName) + (["--participants", ",".join(startParticipants)] if startParticipants else []) + startMembers, startTask + "\n" if startTask else None,
            {"name": startName, "viewKey": startAbout["viewKey"]})
    startState.notice = "start asked of the tooling: %s, with %s" % (startRoutine["selector"], ", ".join(startMembers) or "its executors")
    startState.noticeOf = None
    return None


DIALOG_HANDLERS["routine-slots"] = submitRoutineSlots
