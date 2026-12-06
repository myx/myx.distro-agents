##
## AgentsManagerScreen.Sessions.py -- the root Sessions (Activity): the sessions, their agents, Launchpad, and the kill, the control and the start.
## A part of the manager screen (LocalManagerScreen.py of `myx.distro-.local`): that file executes it, in its own namespace and in the
## order of its PARTS, and it is never run by itself. The part is plain text of the screen, moved whole.
##

## ---- the sessions and their agents ----

## A value as the registry holds it, back as it was: its whitespace was written as `_`,
## and an absent one as `-`.
def unspaced(value):
    return "" if value == "-" else value.replace("_", " ")


## A value that is a name, a key or a path, as it is written: its own `_` stays, since
## nothing tells it from one that stands for a space. An absent one, `-`, is empty.
def absent(value):
    return "" if value == "-" else value


## A date as the registry holds it (2026-10-12_16:57_+0300), in seconds, or None.
def registryEpoch(value):
    try:
        return datetime.datetime.strptime(value, "%Y-%m-%d_%H:%M_%z").timestamp()
    except ValueError:
        return None


## A date of the registry for the left pane, with how long ago it was.
def registryDate(value):
    age = ageText(registryEpoch(value), nowEpoch())
    return unspaced(value) + (" (%s ago)" % age if age else "")


## The mark of a session one of whose runs the provider refused for its API usage limit: the
## row keeps the one wording of it, and its date, in its last field but one.
MARK_LIMIT = "⏳"

## The mark of a session that was refused at all, not only by the provider's usage limit
## (sketch 3.6): every refusal of every run of it added, kept in the row's last field. Shown
## beside MARK_LIMIT, since a session can carry both: the latest wording and the whole count.
MARK_REFUSED = "⛔"

## The states still in flight: a row printed before the phase column says its state here, and its phase is read from it, not taken for closed.
ACTIVE_STATES = ("running", "busy", "starting", "waiting", "paused", "awaiting-review")


## The label of a session's row: its title, and after it the chapter it is in where it has one.
def titledLabel(title, chapter):
    return title + " — " + chapter if chapter else title


## What `--manager-session-list` printed, as the rows of its sessions: rows of TAB-separated
## fields, the first naming the row. A `session` row is followed by its `run` rows, which are
## the runs of that session, its agents, and the one `counters` row is the last line
## (readCounters). The sessions keep the order they come in, the newest first.
## A session shows by its name, or by its id where it has none, with its state at the end of
## its row. A session that is one lone run with no name is no work session to look at: it
## shows plainer, dimmed, by the member that ran and the head of its id.
## After its eight fields a `session` row says of the control thread of the session, the
## tooling's own process that watches its runs: the state that thread stored, when, and
## whether it is `alive`, `gone` or `none`. A session whose thread is gone carries the mark
## of a process that is gone (MARK_GONE) ahead of its state; one whose thread lives, or that
## has none, carries no mark. A row of the eight fields alone says nothing of it: `-`.
## The last field but one is the usage-limit flag of its runs, where the provider refused
## one: the mark of it (MARK_LIMIT) stands ahead of the state, so the session list shows that
## a run stopped on the provider usage limit; the wording with the date it reopens is kept in
## the session (usageLimit) for the pane and for whoever asks.
## The last field but one is every refusal of every run of the session added, not only the one that
## stopped a run (sketch 3.6): the mark of it (MARK_REFUSED) stands ahead of MARK_LIMIT where
## both apply, and the count itself is kept in the session (refused) for whoever asks.
## The last field but one is its chapter, the line its executor set for the stage it is in (S25.14): it stands after the title
## in the label of the row, and in its own line of the left pane, and the session keeps it (chapter).
## The last field is its phase, `active`, `ended` or `closed`: the list's own one rule of an active session
## (AgentsManagerSessionRows.awk), which the lists of `Activity` take as it is. A row without it is `closed`.
def parseSessionRows(text):
    rows = []
    sessions = {}
    for line in text.splitlines():
        fields = line.split("\t")
        if fields[0] == "session" and len(fields) >= 8:
            session = {"id": fields[1], "name": unspaced(fields[2]), "state": fields[3], "started": fields[4],
                       "stateAt": fields[5], "count": fields[6], "tally": fields[7], "runs": [], "lone": False,
                       "usageLimit": fields[12] if len(fields) >= 13 else "-",
                       "refused": fields[13] if len(fields) >= 14 else "-",
                       "chapter": unspaced(fields[14]) if len(fields) >= 15 else "",
                       "phase": fields[15] if len(fields) >= 16 else ("active" if fields[3] in ACTIVE_STATES or fields[3] == "unknown-foreign" else "closed")}
            session["stored"], session["storedAt"], session["control"] = fields[8:11] if len(fields) >= 11 else ("-", "-", "-")
            row = newRow(fields[1], titledLabel(session["name"] or fields[1], session["chapter"]), "record", True, fields)
            row["session"] = session
            limitMark = MARK_LIMIT + " " if session["usageLimit"] != "-" else ""
            refusedMark = MARK_REFUSED + " " if session["refused"] != "-" else ""
            row["tail"] = refusedMark + limitMark + (MARK_GONE + " " if session["control"] == "gone" else "") + session["state"]
            row["look"] = BOLD if session["state"] == "running" else PLAIN
            if len(fields) >= 12:
                ## the total of its tokens, the last field of its row: the narrow column of the list
                session["tokens"] = fields[11]
                row["wide"] = tokensShort(fields[11])
            sessions[fields[1]] = row
            rows.append(row)
        elif fields[0] == "run" and len(fields) >= 12 and fields[1] in sessions:
            sessions[fields[1]]["session"]["runs"].append({
                "session": fields[1], "spawn": fields[2], "member": fields[3], "status": fields[4],
                "live": fields[5], "state": fields[6], "started": fields[7], "resolved": fields[8],
                "host": fields[9], "workspace": fields[10], "activity": fields[11]})
    for row in rows:
        session = row["session"]
        if not session["name"] and len(session["runs"]) == 1:
            session["lone"] = True
            row["label"] = titledLabel("%s %s" % (session["runs"][0]["member"], session["id"][:8]), session["chapter"])
            if row["look"] == PLAIN:
                row["look"] = DIM
    return rows




## The key the live list is kept under, which its read names (`"rows": "sessions"`).
SESSIONS_OF = "sessions"


## What `--manager-session-list` printed, as what the screen keeps of it (SESSIONS_OF).
def parseSessionLevels(text):
    return {SESSIONS_OF: parseSessionRows(text)}


## The rows of the sessions the last read of the list gave, or None until it has answered.
def sessionRowsHeld(state):
    return state.rows.get(SESSIONS_OF)


## What `--manager-session-closed-list` printed, as what the screen keeps of it (CLOSED_OF): the same row form, from the window
## of the append-only index rather than from the live blocks, so the closed list costs what it shows.
CLOSED_OF = "closed-sessions"


def parseClosedLevels(text):
    return {CLOSED_OF: parseSessionRows(text)}


## The rows of the closed window the last read gave, or None until it has answered.
def closedRowsHeld(state):
    return state.rows.get(CLOSED_OF)


## Every session row the screen holds, the live ones first and then the closed window's: what a list that spans both reads from.
def everySessionRow(state):
    held = sessionRowsHeld(state)
    closedHeld = closedRowsHeld(state)
    if held is None and closedHeld is None:
        return None
    return list(held or ()) + list(closedHeld or ())


## A participant of a session, an agent, as a row of a list: its member, its state at the end of its row and for a live one
## its activity. It is a folder (`CheckList`, `Transcript`, `Permissions`), but one that has no id of its own is not: nothing is
## read of it. Its id is the id of its run, or where it has none the place it stands in, `-` and a number.
def participantRow(run, rowId, label):
    row = newRow(rowId, label, "record", run["spawn"] != "-")
    row["run"] = run
    row["tail"] = runStateText(run)
    row["look"] = BOLD if run["live"] == "running" else PLAIN
    return row


## The total of the tokens of a session as its list row gives it, short: the number as
## shortCount gives it, with the `+` the row ends it by where some of its runs are not
## counted in, and what is no number as it is.
def tokensShort(value):
    more = "+" if value.endswith("+") else ""
    return shortCount(value[:len(value) - len(more)]) + more


## The state of an agent, as the registry derives it: `thinking`, `tool`, `waiting`, `idling`, `parked` or `finished`.
## The word says what it is doing already, so nothing is added to it (S27.4).
def runStateText(run):
    return run["state"]




## The line `control` of the left pane of a session: whether its control thread lives, with
## its pid once the read of that one session has given it, and the state that thread stored
## for the session with when it was set. It stands under the state the list derives, and
## each of the two is shown as it is, also where they differ. From the read of the session
## where it has come, which reads the stored state at every call, else from the row of the
## list. `-` where neither says anything of it: a row and a read of before.
def controlText(session, info=None):
    told = (info or {}).get("control") or {"stored": session.get("stored", "-"), "storedAt": session.get("storedAt", "-"),
                                           "control": session.get("control", "-"), "pid": "-"}
    if told["control"] == "-" and told["stored"] == "-":
        return "-"
    thread = told["control"] + (", pid " + told["pid"] if told["control"] == "alive" and told["pid"] != "-" else "")
    stored = "stored " + told["stored"]
    if told["stored"] != "-" and told["storedAt"] != "-":
        stored += ", set " + registryDate(told["storedAt"])
    return thread + "; " + stored


## A moment as a store keeps it, in seconds: the epoch its marks carry, or an ISO stamp. None where neither.
def shortEpoch(epochValue):
    if epochValue.isdigit():
        return float(epochValue)
    return isoEpoch(epochValue)


## What a run does now, as its activity mark says it: the word, the round that wrote it and how long ago. Empty
## where the run kept no mark, since a word a dead process left is no answer.
def activityText(store):
    markWord = (store or {}).get("activity", "-")
    if markWord in ("", "-", None):
        return ""
    ageWord = ageText(shortEpoch(store.get("activityAt", "-")), nowEpoch())
    return unspaced(markWord) + (", round " + store["round"] if store.get("round", "-") not in ("", "-") else "") + (", %s ago" % ageWord if ageWord else "")


## How long ago a run last called a tool, from the last line of its feed that was one. Empty where its feed holds none.
def toolAgeText(run):
    feedLine = (run.get("tool") or "").split(" ", 1)[0]
    ageWord = ageText(isoEpoch(feedLine), nowEpoch())
    return "%s ago" % ageWord if ageWord else ""


## What a run waits on and, while it sits in a Wait, for how long: the sources its stored wait names, counted from the
## second that wait last changed, or from its last milestone where the read does not date it. Empty where it waits on nothing.
def waitingText(run, store):
    store = store or {}
    sources = store.get("waits", "") if run["live"] == "running" else ""
    if not sources:
        return ""
    if run.get("activity") != "waiting":
        return sources
    ageWord = ageText(shortEpoch(store.get("waitAt", "-")), nowEpoch()) or ageText(isoEpoch(store.get("milestoneAt", "")), nowEpoch())
    return sources + (" for " + ageWord if ageWord else "")


## A session's provider-refusal flag while it still holds: the wording its row keeps, with the time it was written. A run
## that has gone on since its own flag was set is dropped, and the flag is dropped with it: a pane that keeps it reads a
## live session as a hang. Empty where the session keeps no wording, or where every run that kept one went on.
def refusalText(runs, wording):
    if wording in ("", "-"):
        return ""
    latestFlag = None
    anyDated = False
    for run in runs:
        store = run.get("store") or {}
        flagAt = store.get("limitAt", "-")
        if not flagAt.isdigit():
            continue
        anyDated = True
        runWentAt = shortEpoch(store.get("activityAt", "-"))
        if runWentAt is not None and float(flagAt) <= runWentAt:
            continue
        latestFlag = float(flagAt) if latestFlag is None else max(latestFlag, float(flagAt))
    ## A run of the session dates its flag and none of those still holds: the wording is dropped with the last of them.
    ## Where no run dates one, the wording stands as the row keeps it.
    if latestFlag is None:
        return "" if anyDated else wording
    return wording + ", set " + registryDate(time.strftime("%Y-%m-%d_%H:%M_%z", time.localtime(latestFlag)))


## The last five events of one live run, under its summary: each its time of day, what it said and how long ago, oldest
## first. A live run that kept none says so, since silence there reads as a hang; a run that has ended says nothing.
def eventLines(run, info, width):
    if not info:
        return []
    events = (info.get("events") or {}).get(run["spawn"]) or []
    lines = []
    for event in events[-5:]:
        moment = isoEpoch(event.split(" ", 1)[0])
        ageWord = ageText(moment, nowEpoch())
        saidTime = time.strftime("%H:%M:%S", time.localtime(moment)) if moment is not None else ""
        eventText = event.split(" ", 1)[1] if " " in event else event
        lines.extend(wrapToCells(" " + saidTime + " " + eventText + (", %s ago" % ageWord if ageWord else ""), max(10, width - 1)))
    if not events and run["live"] == "running":
        lines.extend(wrapToCells(" %s kept no events." % unspaced(run["member"]), max(10, width - 1)))
    return lines


## What the selected session for the left pane, from its row and the rows of its runs: its
## name, or that it is one lone run with no name, then its facts, its state and that of its
## control thread in their colours, when it started and ended; its agents as a table, each
## with its state and since when it runs, or until when it ran. Once the read of that one
## session has come (info), also its tokens, by whom and for what it was founded, and the
## text of its dispatch, and its agents as that read has them. Its id stands last.
def sessionLines(session, width, info=None, limit=0, wrap=True):
    control = controlText(session, info)
    lines = [looked(session["name"] or ("one lone run with no name" if session["lone"] else session["id"]), BOLD)]
    pairs = [
        ("state", session["state"], stateLook(session["state"])),
        ("chapter", session.get("chapter", "")),
        ("control", control, stateLook(control.partition(";")[0])),
        ("started", registryDate(session["started"])),
        ("ended", registryDate(session["stateAt"])),
        ("tokens", tokensText(info["tokens"]) if info and info.get("tokens") else ""),
    ]
    ## A RUN STOPPED ON THE PROVIDER'S USAGE LIMIT: the one wording its row keeps, with the time it was set, under the facts
    ## of its session. A flag its run has gone on past is dropped with it, and a session without one has no such line.
    refusal = refusalText(info["runs"], session.get("usageLimit", "-")) if info and info.get("runs") else \
        ("" if session.get("usageLimit", "-") == "-" else session["usageLimit"])
    if refusal:
        pairs.append(("flag", refusal, stateLook("waiting")))
    dispatch = info["dispatch"] if info else None
    if dispatch:
        if dispatch["founder"] == "no-record":
            pairs.append(("founded", "by a client, whose founder left no record"))
        else:
            pairs.append(("founded", ", ".join(word for word in (
                "by " + dispatch["member"] if dispatch["member"] else "",
                "routine " + dispatch["routine"] if dispatch["routine"] else "",
                "item " + dispatch["item"] if dispatch["item"] else "") if word)))
    runs = info["runs"] if info and info["runs"] else session["runs"]
    lines.extend(factLines(pairs, width))
    if runs:
        lines.extend(headingLines("Agents") + agentsTable(runs, width, wrap))
    lines.extend(dispatchLines(dispatch, width))
    ## THE CHECKLIST OF EACH MEMBER THAT KEPT ONE: what is done, being done and still to do, at a glance.
    for member, items in sorted(((info or {}).get("checklists") or {}).items()):
        lines.extend(headingLines("CheckList of " + member))
        for item in items:
            lines.extend(wrapToCells(item, max(10, width - 1)))
    lines.extend([""] + factLines([("session", session["id"])], width))
    ## THEN WHAT EACH MEMBER KEPT NOTHING OF, and what each run does now: a section left out reads as an unread page, and
    ## `no data` reads as a missing one, so a session with nothing to show is indistinguishable from one that hangs.
    ## These stand after the id, so every line above them keeps the place it had.
    for member in (sorted(set(unspaced(run["member"]) for run in runs)) if info is not None else ()):
        if ((info.get("checklists") or {}).get(member)):
            continue
        lines.extend(headingLines("CheckList of " + member))
        lines.extend(wrapToCells(CHECKLIST_NONE % member, max(10, width - 1)))
    for run in runs:
        store = (info["bySpawn"].get(run["spawn"]) or {}).get("store") if info else None
        told = activityText(store)
        if told:
            lines.extend(factLines([("work", unspaced(run["member"]) + " " + told)], width))
        toolAge = toolAgeText(run) if info else ""
        if toolAge:
            lines.extend(factLines([("last tool", unspaced(run["member"]) + " called %s" % toolAge)], width))
        waiting = waitingText(run, store or {})
        if waiting:
            lines.extend(factLines([("waits on", unspaced(run["member"]) + " " + waiting)], width))
        lines.extend(eventLines(run, info, width))
    return lines


## The total of the tokens of a session, from the `tokens` row of its read: the four
## figures in the short form the line of an agent uses, then whether that is the total of
## a finished session or what was eaten so far, and how many runs are not counted in it.
TOKEN_TOTALS = {"final": "total", "so-far": "so far"}


def tokensText(tokens):
    left = ", %s run%s not counted" % (tokens["unknown"], "" if tokens["unknown"] == "1" else "s") if tokens["unknown"] not in ("", "0", "-") else ""
    if tokens["summed"] in ("", "0", "-"):
        return "not known" + left
    return "in %s, cache read %s, cache write %s, out %s, %s%s" % (
        shortCount(tokens["in"]), shortCount(tokens["cacheRead"]), shortCount(tokens["cacheWrite"]), shortCount(tokens["out"]),
        TOKEN_TOTALS.get(tokens["total"], tokens["total"]), left)


## The columns of the table of the agents of a session, what of a run stands in each, and
## the kind of each (paneTable). A column no agent has a word for is left out.
AGENT_COLUMNS = (
    ("MEMBER", lambda run, store: run["member"], "key"),
    ("STATE", lambda run, store: runStateText(run), "enum"),
    ("SINCE", lambda run, store: unspaced(run["started"]) if run["resolved"] == "-" else "until " + unspaced(run["resolved"]), "text"),
    ("TOKENS", lambda run, store: shortCount(str(sum(int(store[name]) for name in ("in", "cacheRead", "cacheWrite", "out"))))
     if all(store.get(name, "").isdigit() for name in ("in", "cacheRead", "cacheWrite", "out")) else "", "text"),
    ("CLI", lambda run, store: (run.get("headers") or {}).get("cli", ""), "enum"),
    ("MODEL", lambda run, store: unspaced(store.get("model", "-")), "text"),
)


## The agents of a session as a table of the left pane (paneTable), each state in its colour.
def agentsTable(runs, width, wrap=True):
    words = [[column[1](run, run.get("store") or {}) for column in AGENT_COLUMNS] for run in runs]
    shown = [index for index, column in enumerate(AGENT_COLUMNS) if any(line[index] for line in words)]
    head, blocks = paneTable([AGENT_COLUMNS[index][0] for index in shown], [[line[index] or "-" for index in shown] for line in words],
                             max(10, width - 1), wrap=wrap, kinds=[AGENT_COLUMNS[index][2] for index in shown],
                             looks=[[stateLook(line[index]) if AGENT_COLUMNS[index][0] == "STATE" else None for index in shown] for line in words])
    return head + [line for block in blocks for line in block]


## What a session was started with, as far as its read gives it, under a heading of its
## own: the text of its dispatch, whole, broken to the window.
def dispatchLines(dispatch, width):
    if not dispatch or dispatch["founder"] == "no-record" or not dispatch["description"].strip():
        return []
    lines = headingLines("Dispatch")
    for paragraph in dispatch["description"].split("\n"):
        lines.extend(wrapToCells(paragraph, max(10, width - 1)) if paragraph.strip() else [""])
    return lines


## The selected agent of a session for the left pane, from its row, as facts, its state
## and its process in their colours; once the read of that one run has come (info), also
## what it does now, how long since its last tool call, what it waits on while it is alive
## and for how long, its open asks, its model and its token counts, its last milestone, its
## marks and its last events. A run in a Wait (its activity `waiting`) counts that wait from
## the second the stored wait was last written. Its session is the folder it stands in, and
## not said again. Within a limit of lines the last ones go.
def runLines(run, width, info=None, limit=0):
    told = info["bySpawn"].get(run["spawn"]) if info else None
    store = told["store"] if told and told["store"] else {}
    headers = told["headers"] if told else {}
    run = told or run
    asks = [one for one in store.get("asks", "-").split(",") if one and one != "-"]
    milestoneAge = ageText(isoEpoch(store.get("milestoneAt", "")), nowEpoch())
    ## WHAT IT DOES NOW, and what it waits on while it waits: the mark's word and round, how long since its last tool
    ## call, and the sources of its stored wait with the age that wait has run.
    waits = waitingText(run, store)
    toolAge = toolAgeText(run)
    lines = factLines([
        ("state", runStateText(run), stateLook(runStateText(run))),
        ("death", run.get("reason", "")),
        ("status", unspaced(run["status"])),
        ("process", unspaced(run["live"])),
        ("started", registryDate(run["started"])),
        ("ended", registryDate(run["resolved"])),
        ("waits on", waits),
        ("asks", "%d open: %s" % (len(asks), ", ".join(asks)) if asks else ""),
        ("model", ", ".join(word for word in (unspaced(store.get("model", "-")), "cli " + headers["cli"] if headers.get("cli") else "") if word)),
        ("tokens", "in %s, cache read %s, cache write %s, out %s" % tuple(
            shortCount(store[name]) for name in ("in", "cacheRead", "cacheWrite", "out")) if store.get("store") == "store" else ""),
        ("last", store.get("milestone", "") + (", %s ago" % milestoneAge if store.get("milestone") and milestoneAge else "")),
        ("marks", unspaced(store.get("marks", "-")).replace(",", ", ") + (
            " (dismissed by %s)" % store["dismissedBy"] if store.get("dismissedBy") else "")),
        ("host", unspaced(run["host"])),
        ("workspace", unspaced(run["workspace"])),
        ("run", unspaced(run["spawn"])),
        ("work", activityText(store)),
        ("last tool", ("called %s" % toolAge) if toolAge else ""),
    ], width)
    lines.extend(dispatchLines(info.get("dispatch") if info else None, width))
    ## THE PARTICIPANT'S OWN CHECKLIST (, sketch 14.5): the list its CheckList item holds, at the

    ## end of its Summary, as the session Summary shows the lists of its members.
    listed = ((info or {}).get("checklists") or {}).get(run["member"]) or []
    if listed:
        lines.extend(headingLines("CheckList"))
        for item in listed:
            lines.extend(wrapToCells(item, max(10, width - 1)))
    elif info is not None:
        ## ONE THAT KEPT NONE SAYS SO, in the participant's own name: silence there reads as an unread page, and `no data` reads as a missing one.
        lines.extend(wrapToCells(CHECKLIST_NONE % unspaced(run["member"]), max(10, width - 1)))
    lines.extend(eventLines(run, info, width))
    return lines[:limit] if limit else lines


## The members that run in a session, each once, in the order of its runs.
def membersText(session):
    names = []
    seen = set()
    for run in session["runs"]:
        member = run["member"]
        if member not in seen:
            seen.add(member)
            names.append(member)
    return ", ".join(names)


## The sessions of the rows given, for the left pane, as a table (tableSummaryLines): each by its name, its state in its
## colour, with the mark of a control thread that is gone, how long ago it started, how many agents, its tokens and the members
## that run in it. The row of the table of every list of sessions, the root of `Activity` among them.
def sessionsTable(state, held):
    if not held:
        return ["No sessions."]
    now = nowEpoch()
    return tableSummaryLines(state, ("SESSION", "STATE", "AGE", "AGENTS", "TOKENS", "MEMBERS"), [
        [one["label"], one["tail"], ageText(registryEpoch(one["session"]["started"]), now) or "-", one["session"]["count"],
         tokensShort(one["session"]["tokens"]) if one["session"].get("tokens") else "-", membersText(one["session"]) or "-"] for one in held],
        ("key", "enum", "text", "text", "text", "text"), looks=[[None, stateLook(one["tail"])] + [None] * 4 for one in held])


## What a list of sessions holds, for the left pane while the folder is selected, or the row that goes up: the sessions of
## that list in the table of the sessions. None until the list has answered. The sessions of a member are one.
def sessionsSummary(state, path, row, form):
    rows = listedRows(state, path)
    return None if rows is None else sessionsTable(state, [one for one in rows if one.get("session")])


## What a list of agents holds, for the left pane, in the same way: each agent by its member, its state in its colour, the
## session it works in and how long ago it started. None until the list of the sessions has answered.
def agentsSummary(state, path, row, form):
    rows = listedRows(state, path)
    if rows is None:
        return None
    held = [one for one in rows if one.get("run")]
    if not held:
        return ["No agents."]
    now = nowEpoch()
    return tableSummaryLines(state, ("AGENT", "STATE", "SESSION", "AGE"), [
        [one["run"]["member"], one["tail"], one["inSession"], ageText(registryEpoch(one["run"]["started"]), now) or "-"] for one in held],
        ("key", "enum", "text", "text"), looks=[[None, stateLook(one["tail"]), None, None] for one in held])


## ---- the routines to start by hand: `Launchpad` ----

ROUTINE_SUFFIX = ".routine.md"


## The name a session takes from its routine where no other is given: the selector without
## the member that owns the routine and without `.routine.md`.
def routineName(selector, owner):
    name = selector[:-len(ROUTINE_SUFFIX)] if selector.endswith(ROUTINE_SUFFIX) else selector
    if owner and name.startswith(owner + ".") and len(name) > len(owner) + 1:
        name = name[len(owner) + 1:]
    return name


## Whether a routine is started only with members named: the list says so in the last
## field of its row, of a routine that is not startable for that cause alone, its
## executors being any member.
def routineAsksMembers(routine):
    return routine["start"] == "not-startable" and routine.get("needs") == "members"


## What `--manager-routine-list` printed, as rows: `routine` rows of TAB-separated fields,
## in the order they come, by owner and then by selector. A routine shows by its selector
## without `.routine.md`. One the session spawner would not start with no member named
## shows plainer: dimmed, with what the operation says of it, `not-startable` or `broken`,
## at the end of its row. Why stands in the left pane, and Enter does not start it. One
## that is started only with members named shows `members` there, and Enter asks for them. The id
## of a row is the owner and the selector, since two folders may hold a file of one name.
def parseRoutineRows(text):
    rows = []
    for line in text.splitlines():
        fields = line.split("\t")
        if fields[0] != "routine" or len(fields) < 9:
            continue
        routine = {"selector": fields[1], "owner": fields[2], "start": fields[3], "executors": unspaced(fields[4]),
                   "session": unspaced(fields[5]), "title": unspaced(fields[7]), "reason": unspaced(fields[8]),
                   "name": routineName(fields[1], fields[2])}
        label = fields[1][:-len(ROUTINE_SUFFIX)] if fields[1].endswith(ROUTINE_SUFFIX) else fields[1]
        routine["label"] = label
        routine["needs"] = fields[9] if len(fields) > 9 else "-"
        row = newRow(fields[2] + "/" + fields[1], label, "record", False, fields)
        row["routine"] = routine
        if routineAsksMembers(routine):
            row["tail"] = "members"
        elif routine["start"] != "startable":
            row["tail"] = routine["start"]
            row["look"] = DIM
        rows.append(row)
    return rows


## The word of a routine's start: the one the list prints of it, or `members` for one that
## is started with members named.
def routineStart(routine):
    return "members" if routineAsksMembers(routine) else routine["start"]


## The selected routine for the left pane, from its row: its title, then as facts its file,
## the member that owns it, who runs it, the kind of its session, and whether it is started
## here, in its colour: under which name, or why not.
def routineLines(routine, width):
    startable = routine["start"] == "startable"
    return ([looked(routine["title"], BOLD)] if routine["title"] else []) + factLines([
        ("routine", routine["selector"]),
        ("owner", routine["owner"]),
        ("executors", routine["executors"]),
        ("session", "coworking: members working together in one session" if routine["session"] == "coworking" else routine["session"]),
        ("start", routineStart(routine) + (": its members are asked for" if routineAsksMembers(routine) else ""), stateLook(routineStart(routine))),
        ("name", "%s, unless another is typed" % routine["name"] if startable else ""),
        ("why", "" if startable else routine["reason"]),
    ], width)


## The free prompt for the left pane: what a prompt typed there starts.
def freePromptLines(width):
    lines = []
    for text in ("A prompt typed here starts a new coworking session, opened by the coordinator, with that prompt as its brief.",
                 "Enter opens its dialog: who runs it, the prompt, the name of the session. An empty prompt starts nothing."):
        lines.extend(wrapToCells(text, max(10, width - 1)))
    return lines


## What `Launchpad` holds, for the left pane while the row that goes up is selected
## there, or its own row in the list of the sessions: as its caption how many routines, how
## many of them are started here, how many once members are named, and how many are not;
## then every routine of the list, in its order, as a table (tableSummaryLines): its name,
## the name its session takes, its start in its colour, its owner, its title, and the kind of
## its session where any routine names one. None until its read has answered.
def routinesSummary(state, path, row, form):
    rows = state.rows.get(levelKey(path))
    if rows is None:
        return None
    routines = [held["routine"] for held in rows if held.get("routine")]
    if not routines:
        return ["No routines."]
    sessions = any(routine["session"] for routine in routines)
    return tableSummaryLines(state, ("ROUTINE", "START", "OWNER", "TITLE") + (("SESSION",) if sessions else ()), [
        [routine["name"], routineStart(routine), routine["owner"] or "-", routine["title"] or "-"] + ([routine["session"] or "-"] if sessions else [])
        for routine in routines], ("key", "enum", "text", "text", "enum"),
        looks=[[None, stateLook(routineStart(routine)), None, None, None] for routine in routines])


## The row of a session in the list of the sessions, by its id, or None.
def sessionRowOf(state, sessionId):
    for row in sessionRowsHeld(state) or ():
        if row["id"] == sessionId and row.get("session"):
            return row
    return None


## What `k` acts on at that row, or None where the row is no session and no agent: its
## kind, the id the operation is given, what it shows as, and under "runs" its runs that
## are alive, which are what the operation ends. A session: every live run of it. An
## agent: that agent alone, by its own id.
def killTargetOf(state, row):
    if row is None:
        return None
    if row.get("session") and row["session"]["id"] not in ("", "-"):
        session = row["session"]
        return {"kind": "session", "id": session["id"], "label": row["label"], "session": session,
                "runs": [run for run in session["runs"] if run["live"] == "running"]}
    if row.get("run"):
        run = row["run"]
        sessionRow = sessionRowOf(state, run["session"])
        return {"kind": "run", "id": run["spawn"], "label": run["member"], "run": run,
                "sessionLabel": sessionRow["label"] if sessionRow else run["session"],
                "runs": [run] if run["live"] == "running" and run["spawn"] not in ("", "-") else []}
    return None


## Whether `k` acts on that row: a session that is not finished, whatever lives of it,
## since its kill finishes it; and an agent with a live run.
def killFits(state, row):
    target = killTargetOf(state, row)
    if target is None:
        return False
    if target["kind"] == "session":
        return target["session"]["state"] != SESSION_FINISHED
    return bool(target["runs"])


## Why `k` does nothing at a row it is for: the session is finished, the agent is not alive.
def killRefusal(state, row):
    target = killTargetOf(state, row)
    if target is None:
        return ""
    return "this session is finished" if target["kind"] == "session" else "this agent is not alive"


## The rows `--manager-session-kill` prints, a kill and the plan of one alike, each by its
## name with the names of its fields after the first: a `kill` row for each run the id
## names; a `dismiss` row for each question of it that waited; a `close` row for each
## record of it that was left open; and last, for a whole session, the one `finish` row
## that sums them: how many were ended, dismissed and closed, and the state it reads.
KILL_ROWS = {
    "kill": ("session", "spawn", "member", "outcome", "status", "pids", "item"),
    "dismiss": ("session", "question", "asker", "outcome"),
    "close": ("session", "spawn", "member", "outcome", "item"),
    "finish": ("session", "ended", "dismissed", "closed", "state"),
}
## What each <outcome> of a `kill` row means, in words, and the words it is counted under
## in the bottom line. An outcome that is not listed here shows as it is printed.
KILL_OUTCOMES = {
    "ended": ("ended", "ended"),
    "killed": ("killed: it took KILL", "killed"),
    "not-ended": ("not ended: a process is still there after TERM and KILL", "not ended"),
    "no-process": ("was not running", "was not running"),
    "other-host": ("not signalled: it runs on another host", "not signalled"),
    "no-spawn-id": ("not signalled: it has no id of its own", "not signalled"),
    "host-unrecorded": ("not signalled: its record names no host", "not signalled"),
    "would-end": ("would be ended", "would be ended"),
}
## The same of a `dismiss` row, and of a `close` row.
DISMISS_OUTCOMES = {
    "dismissed": ("dismissed", "dismissed"),
    "not-dismissed": ("not dismissed: it waits still", "not dismissed"),
    "would-dismiss": ("would be dismissed", "would be dismissed"),
}
CLOSE_OUTCOMES = {
    "closed": ("closed", "closed"),
    "not-closed": ("not closed: it is open still", "not closed"),
    "left": ("left to its supervising shell, which lives and closes it", "left open"),
    "would-close": ("would be closed", "would be closed"),
}
## The outcomes of a `kill` row of a plan that say the run lives, and would be ended.
KILL_LIVES = ("would-end",)
## How many rows of one sort the confirmation of a kill sets out, before it counts the rest.
KILL_SHOWN = 6


## What `--manager-session-kill` printed, as its rows by their names (KILL_ROWS), each row
## by the names of its fields. A line that is none of them, and one too short, is left out.
def parseKillRows(text):
    rows = dict((name, []) for name in KILL_ROWS)
    for line in text.splitlines():
        fields = line.split("\t")
        names = KILL_ROWS.get(fields[0])
        if names and len(fields) > len(names):
            rows[fields[0]].append(dict(zip(names, fields[1:])))
    return rows


## A count as the operation gives it, with its word, in the plural where it is not one.
def countWords(count, word):
    return "%s %s" % (count, word if str(count) == "1" else word + "s")


## The read of what the kill of that target would do: its key in READS and its words, or
## the key and None where no operation gives it.
def killPlanRead(state, target):
    key = "plan:kill:" + target["kind"]
    return key, readWords(READS[key], state, {"id": target["id"]}, False) if READS.get(key) else None


## What the kill of that target would do, as its plan was read: its rows by their names,
## and "". Or None, and the line the confirmation says in their place: while the plan is
## being read, where its read failed, and where it printed no row of a kill.
def killPlanOf(state, target):
    key, words = killPlanRead(state, target)
    plan = state.plans.get(key)
    if words is None or plan is None or plan["words"] != words:
        return None, "What it does besides, the questions it dismisses and the records it closes, is being read."
    if plan["error"]:
        return None, "What it does besides could not be read: %s" % plan["error"]
    if not any(plan["rows"].values()):
        return None, "What it does besides is not known: its plan printed no row."
    return plan["rows"], ""


## Whether something of that target lives, and so is killed, not only closed: by the plan
## where it was read, how many it would end; until then by the live runs the list gave. An
## agent is killed only while it lives.
def killLives(target, rows):
    if target["kind"] != "session":
        return True
    if rows is None:
        return bool(target["runs"])
    if rows["finish"]:
        return rows["finish"][-1]["ended"] != "0"
    return any(kill["outcome"] in KILL_LIVES for kill in rows["kill"])


## The lines of a plan for the confirmation: what would be dismissed, and for a whole
## session, ahead of it, what would be ended, and after it what would be closed and the
## state the session reads now. Each with its count, from the row that sums them where
## there is one, and under it its rows, no more than KILL_SHOWN of a sort.
def killPlanLines(target, rows):
    whole = target["kind"] == "session"
    members = dict((kill["spawn"], kill["member"]) for kill in rows["kill"])
    ending = [kill for kill in rows["kill"] if kill["outcome"] in KILL_LIVES]
    finish = rows["finish"][-1] if rows["finish"] else {}
    lines = []

    def part(count, said, none, shown):
        lines.append(said if str(count) != "0" else none)
        lines.extend(shown[:KILL_SHOWN])
        if len(shown) > KILL_SHOWN:
            lines.append("  and %d more" % (len(shown) - KILL_SHOWN))

    if whole:
        count = finish.get("ended", len(ending))
        part(count, "It ends " + countWords(count, "agent") + " the hard way: no closure runs, none is asked anything.",
             "No agent of it is alive: nothing is ended.",
             ["  %-18s pid %s  %s" % (kill["member"], kill["pids"], unspaced(kill["spawn"])) for kill in ending])
    count = finish.get("dismissed", len(rows["dismiss"]))
    part(count, "It dismisses " + countWords(count, "question") + (" of it that waits:" if str(count) == "1" else " of it that wait:"),
         "No question of it waits: nothing is dismissed.",
         ["  %s  asked by %s" % (dismiss["question"], members.get(dismiss["asker"], dismiss["asker"])) for dismiss in rows["dismiss"]])
    if whole:
        count = finish.get("closed", len(rows["close"]))
        part(count, "It closes " + countWords(count, "record") + " of it left open:",
             "No record of it is left open: nothing is closed.",
             ["  %-18s %s" % (close["member"], unspaced(close["item"])) for close in rows["close"]])
        if finish:
            lines.append("The session reads %s now." % unspaced(finish["state"]))
    return lines


## What the confirmation of a kill says, exactly: what is ended, by which id, and how, and
## from the plan of the kill (`rows`, killPlanOf) what is dismissed and closed with it.
## Until the plan was read: what the list gave of it, and `note`, the line that says the
## plan is being read or why there is none.
def killSays(target, rows=None, note=""):
    lives = killLives(target, rows)
    if target["kind"] == "session":
        lines = ["%s the session %s" % ("KILL" if lives else "CLOSE", target["label"]),
                 "session %s" % target["id"]]
        if rows is not None:
            lines.extend(killPlanLines(target, rows))
        else:
            alive = target["runs"]
            if alive:
                lines.append("%s the hard way: no closure runs, none is asked anything." % (
                    "Its 1 live agent ends" if len(alive) == 1 else "Its %d live agents end" % len(alive)))
            else:
                lines.append("No agent of it is alive: nothing is ended.")
            lines.extend("  %-18s %-16s %s" % (run["member"], runStateText(run), unspaced(run["spawn"])) for run in alive[:KILL_SHOWN])
            if len(alive) > KILL_SHOWN:
                lines.append("  and %d more" % (len(alive) - KILL_SHOWN))
            lines.append(note)
    else:
        run = target["run"]
        lines = ["KILL the agent %s alone" % target["label"],
                 "run %s, %s" % (target["id"], runStateText(run)),
                 "of the session %s" % target["sessionLabel"]
                 + (" (%s)" % run["session"] if target["sessionLabel"] != run["session"] else ""),
                 "It ends the hard way: no closure runs, it is asked nothing. The others run on."]
        if run["spawn"] == run["session"]:
            lines.append("It is the founder: its id is its session's. It alone is ended, not the session.")
        lines.extend(killPlanLines(target, rows) if rows is not None else [note])
    if lives:
        lines.append("The word %s, typed whole, and Kill or Enter: that kills. Cancel and Esc kill nothing." % KILL_WORD)
    else:
        lines.append("The word %s, typed whole, and Close or Enter: that finishes the session. Cancel and Esc do nothing." % KILL_WORD)
    return lines


## The confirmation of a kill as it stands now, at every turn while it is open: what it
## says, from the plan once that was read; and where nothing of the session lives, the
## title, the button and the word of a close (the dialog "close") in place of a kill's.
## The plan is read when the dialog opens and not again while it stands, so its text does
## not change under the word. A kill whose plan could not be read is not asked for: its
## dialog says that, and has Cancel alone.
def fillKill(state, dialog):
    target = dialog["about"]["target"]
    rows, note = killPlanOf(state, target)
    key, words = killPlanRead(state, target)
    plan = state.plans.get(key)
    ## THE FIRST PRESS STANDS (sketch 5.4: the kill is at the first try): a press that came while the plan was still being read waits for it, and the kill is asked once the plan has
    ## answered, with no second press.
    if dialog["about"].get("pressed") and words is not None and plan is not None and plan["words"] == words and not plan["error"] and state.dialog is dialog:
        dialog["about"]["pressed"] = False
        killAsked(state, dialog)
        closeDialog(state)
        return
    if words is not None and plan is not None and plan["words"] == words and plan["error"]:
        ## its plan could not be read: the kill is not asked for. The dialog says so, takes
        ## no word, and offers nothing but to leave it
        dialog["buttons"] = [button for button in DIALOGS[dialog["name"]]["buttons"] if button[0] == "cancel"]
        dialog["controls"] = [control for control in dialog["controls"] if control["name"] == "about"]
        dialog["focus"] = 0
        dialogControl(dialog, "about")["lines"] = [
            "The %s %s" % ("session" if target["kind"] == "session" else "agent", target["label"]),
            "%s %s" % ("session" if target["kind"] == "session" else "run", target["id"]),
            "What its kill would do could not be read: %s" % plan["error"], KILL_SAYS["unreadable"]]
        return
    declared = DIALOGS["kill" if killLives(target, rows) else "close"]
    dialog["name"] = "kill" if killLives(target, rows) else "close"
    dialog["buttons"] = list(declared["buttons"])
    for held, control in zip(dialog["controls"], declared["controls"]):
        held.update((field, control[field]) for field in ("label", "required") if field in control)
    dialog["title"] = "%s the session" % declared["title"] if target["kind"] == "session" else "%s the agent %s" % (declared["title"], target["label"])
    dialogControl(dialog, "about")["lines"] = killSays(target, rows, note)


## `k`: asks for the confirmation of the kill of the selected session or agent, in a
## dialog that says exactly what will be killed, dismissed and closed: the plan of that
## kill is read anew for it. On a row that is no session and no agent, on a session
## that is finished and on an agent that is not alive the key says its line in the status
## line (killRefusal) and this is not reached.
def askKill(state, row):
    target = killTargetOf(state, row)
    if target is None or not killFits(state, row):
        return ""
    state.answer = None
    ## the answer belongs to the item the key was pressed on, whatever is selected when it comes
    target["viewKey"] = viewKeyOf(state)
    key, words = killPlanRead(state, target)
    state.plans.pop(key, None)
    state.forced.add(key)
    fillKill(state, openDialog(state, "kill", None, {"target": target}))
    return ""


## Kill, or Close, in the dialog of a kill. Exactly the word does it, and any other word
## is refused there. The kill is asked of the tooling at the first press, with the plan as
## the dialog showed it: the plan is not read again, and a plan that has changed meanwhile
## does not ask for the word a second time. A press while the first read of the plan has
## not answered does nothing, and says so. Where no operation gives a plan there is none to
## show, and the kill is asked for at once.
def submitKill(state, dialog, button):
    key, words = killPlanRead(state, dialog["about"]["target"])
    if words is not None:
        plan = state.plans.get(key)
        if plan is None or plan["words"] != words:
            dialog["about"]["pressed"] = True
            return KILL_SAYS["unread"]
    killAsked(state, dialog)
    return None


## The kill a confirmation named is asked of the tooling: the operation is called once,
## with the id of what the dialog named.
def killAsked(state, dialog):
    target = dialog["about"]["target"]
    askCall(state, "kill", target["id"], callWords("kill:" + target["kind"], target["id"]), None,
            {"viewKey": target["viewKey"]})
    said = "kill asked of the tooling: the %s %s" if dialog["name"] == "kill" else "close asked of the tooling: the %s %s"
    state.notice = said % ("session" if target["kind"] == "session" else "agent", target["label"])
    state.noticeOf = None


DIALOG_HANDLERS["kill"] = submitKill
DIALOG_HANDLERS["close"] = submitKill
DIALOG_FILLS["kill"] = fillKill
DIALOG_FILLS["close"] = fillKill


## What `--manager-session-kill` printed: a `kill` row for each run the id names, with
## what happened to it, then a `dismiss` row for each question and a `close` row for each
## record, and for a whole session the `finish` row that sums them. Given back: a line
## for each row, for the left pane, and for the bottom line the summing row, or, where
## the operation printed none, how many rows had each outcome.
def killAnswer(text):
    rows = parseKillRows(text)
    members = dict((kill["spawn"], kill["member"]) for kill in rows["kill"])
    lines = []
    counts = []

    def said(outcomes, outcome):
        words, counted = outcomes.get(outcome, (outcome, outcome))
        for count in counts:
            if count[0] == counted:
                count[1] += 1
                break
        else:
            counts.append([counted, 1])
        return words

    for kill in rows["kill"]:
        lines.append("  %-18s %s" % (kill["member"], said(KILL_OUTCOMES, kill["outcome"])))
    for dismiss in rows["dismiss"]:
        lines.append("  question %s of %s: %s" % (dismiss["question"], members.get(dismiss["asker"], dismiss["asker"]),
                                                  said(DISMISS_OUTCOMES, dismiss["outcome"])))
    for close in rows["close"]:
        lines.append("  record of %s: %s" % (close["member"], said(CLOSE_OUTCOMES, close["outcome"])))
    if rows["finish"]:
        finish = rows["finish"][-1]
        lines.append("  the session reads %s" % unspaced(finish["state"]))
        return lines, "%s ended, %s dismissed, %s closed: the session reads %s" % (
            finish["ended"], finish["dismissed"], finish["closed"], unspaced(finish["state"]))
    return lines, ", ".join("%d %s" % (count, counted) for counted, count in counts)


## The session `c` acts on at that row, or None where the row is no session: the control
## thread is a session's, so an agent of one, a section and `Launchpad` have none.
def controlTargetOf(state, row):
    if row is None or not row.get("session"):
        return None
    return row["session"] if row["session"]["id"] not in ("", "-") else None


## Whether the left pane names `c` under that row: a session that is not finished and whose
## control thread does not live, by what the list said of both. The key itself is taken on
## every session: whether a thread is started is the operation's to say.
def controlFits(state, row):
    session = controlTargetOf(state, row)
    return session is not None and session.get("control") in ("gone", "none") and session["state"] != "finished"


## `c`: asks the tooling to start the control thread of the selected session again. No
## confirmation is asked: the operation ends nothing, and starts nothing where a thread
## lives or none is needed. A row that is no session says in a box that there is nothing to
## control there. A start that was asked for and is not answered yet is not asked for a
## second time, and a box says so.
def askControl(state, row):
    session = controlTargetOf(state, row)
    if session is None:
        return tell(state, "Control thread", "c: nothing to control here: c starts the control thread of a session")
    if "action:control:" + session["id"] in state.asked:
        return tell(state, "Control thread", "c: the control thread of this session is asked for already, and its answer has not come")
    askCall(state, "control", session["id"], callWords("control", session["id"]), None)
    return "control thread asked of the tooling: the session %s" % row["label"]


## `p` and `r` (S7.19): ask the tooling to pause the selected session, or to resume it, through `--manager-session-pause` and
## `--manager-session-resume` (S19.1). No confirmation is asked: a pause holds the runs at their next pause point and ends nothing,
## and a resume lets them go on. A row that is no session says so in a box. One asked for and not answered yet is not asked again.
def askPauseOrResume(state, row, which):
    key = "p" if which == "pause" else "r"
    title = "Pause" if which == "pause" else "Resume"
    session = controlTargetOf(state, row)
    if session is None:
        return tell(state, title, "%s: nothing to %s here: %s acts on a session, or on an agent of one" % (key, which, key))
    if "action:%s:%s" % (which, session["id"]) in state.asked:
        return tell(state, title, "%s: the %s of this session is asked for already, and its answer has not come" % (key, which))
    askCall(state, which, session["id"], callWords(which, session["id"]), None)
    return "%s asked of the tooling: the session %s" % (which, row["label"])


def askPause(state, row):
    return askPauseOrResume(state, row, "pause")


def askResume(state, row):
    return askPauseOrResume(state, row, "resume")


## `s` (S7.19, the human-owner's ruling): the soft stop. The selected session, or the one agent, is asked of `--manager-session-stop`:
## its runs are dismissed the proper way and end themselves at their next Wait, their handback given. No confirmation is asked, since
## nothing is signalled and no closure is skipped; the hard way is `k`, the kill, with its word. The target is the kill's own.
def askStop(state, row):
    target = killTargetOf(state, row)
    if target is None:
        return tell(state, "Stop", "s: nothing to stop here: s acts on a session, or on an agent of one")
    if "action:stop:" + target["id"] in state.asked:
        return tell(state, "Stop", "s: the stop of this %s is asked for already, and its answer has not come" % ("session" if target["kind"] == "session" else "agent"))
    askCall(state, "stop", target["id"], callWords("stop:" + target["kind"], target["id"]), None)
    return "stop asked of the tooling: the %s %s" % ("session" if target["kind"] == "session" else "agent", target["label"])


## `R` (S7.19, the human-owner's ruling): a restart is a start again of what has stopped or finished, never of what runs. Asked of the
## tooling at once, `--manager-session-restart --session-id <id>` on a session (its founding run) and with `--run` on an agent; the
## operation itself says `live` of a run that still runs. Its answer's rows are said in words (restartAnswered).
def askRestart(state, row):
    target = killTargetOf(state, row)
    if target is None:
        return tell(state, "Restart", "R: nothing to restart here: R acts on a session, or on an agent of one")
    if "action:restart:" + target["id"] in state.asked:
        return tell(state, "Restart", "R: the restart of this %s is asked for already, and its answer has not come" % ("session" if target["kind"] == "session" else "agent"))
    askCall(state, "restart", target["id"], callWords("restart:" + target["kind"], target["id"]), None)
    return "restart asked of the tooling: the %s %s" % ("session" if target["kind"] == "session" else "agent", target["label"])


## What each <outcome> of a `control` row means, in words. An outcome that is not listed
## here shows as it is printed.
CONTROL_OUTCOMES = {
    "started": "started",
    "alive": "alive already",
    "not-needed": "not needed",
    "not-started": "not started",
}


## What `--manager-session-control-start` printed: one `control` row for the session, with
## what became of the start. Given back: its words broken to the pane, for the left pane,
## and the same words in one line, for the bottom line: the outcome, the pid of the thread
## that was started or lives already, and the reason the row gives, a TAB of it as a space.
def controlAnswer(text, width):
    lines = []
    said = []
    for line in text.splitlines():
        fields = line.split("\t")
        if fields[0] != "control" or len(fields) < 5:
            continue
        words = CONTROL_OUTCOMES.get(fields[2], fields[2])
        if fields[3] != "-":
            words += ", pid " + fields[3]
        reason = unescaped(fields[4])
        if reason:
            words += ": " + reason
        said.append(" ".join(words.split()))
        lines.extend("  " + part for part in wrapToCells(words, max(10, width - 3)))
    return lines, "control: " + ("; ".join(said) if said else "the operation named no session")


## Enter on a routine of `Launchpad`. One the session spawner would not start gets
## the information box: the routine, who executes it, and why it is not started; nothing
## is asked. One that is started only with members named gets the dialog of its members.
## For another its dialog opens: what the session is to work on, and the name the session
## takes from its routine, to be typed over. Start there starts the routine, Cancel and
## Esc start nothing.
def askLaunch(state, row):
    routine = row.get("routine") if row else None
    if routine is None:
        return ""
    if routine["start"] != "startable" and not routineAsksMembers(routine):
        return ""
    ## the members each entry of the routine can take are asked of the tooling first, for every start (askRoutineSlots, Launch.py): a `<type>-?` of its executors is chosen in a form
    ## of its own, and a routine with none goes on to the dialogs below (askLaunchPlain)
    return askRoutineSlots(state, row)


## The dialogs of a routine that asks no choice of a member: its members to check where any member may take it, else its task and its name.
def askLaunchPlain(state, row):
    routine = row.get("routine") if row else None
    if routine is None:
        return ""
    if routineAsksMembers(routine):
        state.answer = None
        openDialog(state, "members", {"about": {"lines": [
            ("routine", routine["selector"]),
            ("executors", "any member: the ones checked below start it, in one session"),
            ("session", "coworking: members working together in one session" if routine["session"] == "coworking" else routine["session"]),
        ]}}, {"routine": routine, "viewKey": viewKeyOf(state)})
        return ""
    if routine["start"] != "startable":
        return ""
    state.answer = None
    openDialog(state, "routine", {
        "about": {"lines": [
            ("routine", routine["selector"]),
            ("executors", "%s: it runs as its executors, whoever is at the console" % routine["executors"]),
            "With no name the session shows by its id.",
        ]},
        "name": {"value": routine["name"]},
    }, {"routine": routine, "viewKey": viewKeyOf(state)})
    return ""


## Whether Enter starts the routine of that row: one the session spawner would start, with
## no member named or with the members its dialog asks for.
def launchFits(state, row):
    return bool(row and row.get("routine") and (row["routine"]["start"] == "startable" or routineAsksMembers(row["routine"])))


## Why Enter starts no routine at that row: what the operation says of its start.
def launchRefusal(state, row):
    routine = row.get("routine") if row else None
    if routine is None:
        return ""
    return "%s is not started from here: %s" % (routine["label"], routine["reason"] or routine["start"])


## Whether the routine of that row cannot be started from here: one the session spawner
## would not start, and that is not one its members alone are to be named for.
def unstartedFits(state, row):
    return bool(row and row.get("routine")) and not launchFits(state, row)


## Enter and Right, and a click that opens, on a routine that cannot be started: the
## information dialog, with the routine, who executes it, and why, the reason as the
## operation gives it. Nothing is started and no operation is called.
def askUnstarted(state, row):
    routine = row.get("routine") if row else None
    if routine is None:
        return ""
    return tell(state, "The routine is not started", [
        "%s cannot be started from here." % routine["label"],
        ("routine", routine["selector"]),
        ("owner", routine["owner"]),
        ("executors", routine["executors"] or "none are named"),
        ("start", routine["start"]),
        ("why", routine["reason"] or "the operation says no more"),
    ], "information")


## The members that can be started from here, as the options of a dialog that offers them:
## those of the list of the team that are not refused (memberRefusal), in its order. None
## until that list was read.
def memberOptions(state):
    if pluginLevel("team") not in state.rows:
        return None
    return [(row["member"]["name"], row["member"]["name"]) for row in state.rows[pluginLevel("team")]
            if row.get("member") and not memberRefusal(row["member"])]


## The dialog of a routine's members gets its boxes once the list of the team was read:
## one for each member that can be started from here.
def fillMembers(state, dialog):
    control = dialogControl(dialog, "members")
    options = memberOptions(state)
    if control["options"] or options is None:
        return
    control["options"] = options
    if not options:
        control["empty"] = "no member can be started from here"


## OK in the dialog of a routine's members. With no member checked it is refused there.
## Else the routine is started through the operation, once: ONE session with all the
## members checked, in the order of the list, named after the routine by the operation,
## and what was typed as what the session is to work on goes on its standard input.
def submitMembers(state, dialog, button):
    control = dialogControl(dialog, "members")
    members = [name for name, label in control["options"] if name in control["value"]]
    routine = dialog["about"]["routine"]
    task = dialogValue(dialog, "task").strip()
    askCall(state, "launch", routine["selector"], callWords("launch", routine["selector"]) + members,
            task + "\n" if task else None, {"name": "", "viewKey": dialog["about"]["viewKey"]})
    state.notice = "start asked of the tooling: %s, with %s" % (routine["selector"], ", ".join(members))
    state.noticeOf = None
    return None


DIALOG_FILLS["members"] = fillMembers
DIALOG_HANDLERS["members"] = submitMembers


## Start in the dialog of a routine: the routine is started through the operation, once,
## by its selector, under the name that was left or typed, or under none where it was
## emptied; what was typed as what the session is to work on goes on its standard input,
## and nothing goes there where nothing was typed.
def submitRoutine(state, dialog, button):
    routine = dialog["about"]["routine"]
    name = dialogValue(dialog, "name").strip()
    task = dialogValue(dialog, "task").strip()
    askCall(state, "launch", routine["selector"], callWords("launch", routine["selector"], name),
            task + "\n" if task else None, {"name": name, "viewKey": dialog["about"]["viewKey"]})
    state.notice = "start asked of the tooling: %s, %s" % (routine["selector"], "named " + name if name else "with no name")
    state.noticeOf = None
    return None


## Who a prompt is run by, as the list of its dialog offers it: first what the free prompt
## starts where nobody is named, a new coworking session the coordinator opens by the
## default routine, and after it each member that can be started from here, which is then
## started alone with the prompt, in a session of its own.
PROMPT_DEFAULT = ("", "magic-coordinator: a new coworking session, by the default routine")


## Opens the dialog of a prompt, its list on that member, or on the default where none is
## named, under that title.
def openPrompt(state, who, title):
    state.answer = None
    openDialog(state, "prompt", {
        "about": {"lines": [
            "The prompt is the brief of a new session. It goes to the operation on its standard input.",
            "No secret belongs in it: a brief shows on the command line of the CLI.",
        ]},
        "who": {"options": [PROMPT_DEFAULT] + (memberOptions(state) or []), "value": who},
    }, {"viewKey": viewKeyOf(state), "filled": memberOptions(state) is not None}, title)
    return ""


## The dialog of a prompt gets the members of its list once the list of the team was read.
def fillPrompt(state, dialog):
    options = memberOptions(state)
    if dialog["about"]["filled"] or options is None:
        return
    dialog["about"]["filled"] = True
    dialogControl(dialog, "who")["options"].extend(options)


## Enter on the free prompt of `Launchpad`: its dialog opens, who runs it, the prompt,
## and the name of the session.
def askPrompt(state, row):
    return openPrompt(state, "", "Free prompt")


## Start in the dialog of a prompt. An empty prompt never comes here: the prompt is declared
## required, since the operation would start a session on its brief block alone, and the
## engine of the dialogs holds that. The session is started through
## the operation, once, with the prompt on its standard input and no word of it among its
## arguments: by the default routine where the list stands on its first row, as the free
## prompt always was; or the member the list stands on, alone, as `n` starts one.
def submitPrompt(state, dialog, button):
    prompt = dialogValue(dialog, "prompt").rstrip("\n")
    who = dialogValue(dialog, "who")
    name = dialogValue(dialog, "name").strip()
    named = "named " + name if name else "with no name"
    if who:
        askCall(state, "start", who, callWords("start", who, name), prompt + "\n", {"viewKey": dialog["about"]["viewKey"]})
        state.notice = "start asked of the tooling: the member %s, %s" % (who, named)
    else:
        askCall(state, "prompt", "free", callWords("prompt", "", name), prompt + "\n",
                {"name": name, "viewKey": dialog["about"]["viewKey"]})
        state.notice = "start asked of the tooling: a free prompt, %s" % named
    state.noticeOf = None
    return None


DIALOG_HANDLERS["routine"] = submitRoutine
DIALOG_HANDLERS["prompt"] = submitPrompt
DIALOG_FILLS["prompt"] = fillPrompt


## What `--spawn-session` printed: `SESSION_ID=`, `ROUTINE=` and `MEMBERS=`, a line
## each, and ahead of them what it noted. Given back: the lines for the left pane, with
## the name the start was asked under, and one line for the bottom line.
def startAnswer(text, name, width):
    told = {}
    notes = []
    for line in text.splitlines():
        field, equals, value = line.partition("=")
        if equals and field in ("SESSION_ID", "ROUTINE", "MEMBERS"):
            told[field] = value.strip()
        elif line.strip():
            notes.append(line.strip())
    lines = fieldLines([
        ("session", told.get("SESSION_ID", "")),
        ("name", (name or "none: it shows by its id") if told.get("SESSION_ID") else ""),
        ("routine", told.get("ROUTINE", "")),
        ("members", ", ".join(told.get("MEMBERS", "").split())),
    ] + [("note", note) for note in notes], width)
    if told.get("SESSION_ID"):
        return lines, "started: session %s%s" % (told["SESSION_ID"], ", members " + ", ".join(told["MEMBERS"].split()) if told.get("MEMBERS") else "")
    return lines, "the start answered no session id"


ACTION_HANDLERS["kill"] = askKill
ACTION_HANDLERS["control"] = askControl
ACTION_HANDLERS["pause"] = askPause
ACTION_HANDLERS["resume"] = askResume
ACTION_HANDLERS["stop"] = askStop
ACTION_HANDLERS["restart"] = askRestart
ACTION_HANDLERS["launch"] = askLaunch
ACTION_HANDLERS["prompt"] = askPrompt
ACTION_HANDLERS["unstarted"] = askUnstarted
ACTION_FITS["kill"] = killFits
ACTION_FITS["control"] = controlFits
ACTION_FITS["launch"] = launchFits
ACTION_FITS["unstarted"] = unstartedFits
ACTION_REFUSALS["kill"] = killRefusal
ACTION_REFUSALS["launch"] = launchRefusal

## What the left pane shows of the row selected in a list of sessions, among the participants of a session, and in a list of
## agents: the facts of a session or of an agent, its summary. The log of a participant is its Transcript's (participantFocus).
## None where the row has nothing of its own to show.
def sessionsFocus(state, row):
    if row.get("session"):
        return sessionLines(row["session"], state.viewWidth, state.view["info"], wrap=state.wrap)
    if row.get("run"):
        return runLines(row["run"], state.viewWidth, state.view["info"])
    return None


## ... of the item selected in the folder of a participant: at its `Transcript` the summary of the participant, unless the log or

## the raw log is shown (the modes of the left window are that item's), which the pane then draws from its feed; at its `CheckList`
## nothing of its own, since the pane shows the text that was read, rendered as Markdown is.
def participantFocus(state, row):
    run = participantRunAt(state, state.path)
    if run is None or row["kind"] != "transcript" or logShown(state, row):
        return None
    return runLines(run, state.viewWidth, state.view["info"])


## ... of the row selected in `Launchpad`: the routine, or the free prompt.

def launchFocus(state, row):
    if row.get("routine"):
        return routineLines(row["routine"], state.viewWidth)
    if row["kind"] == "free":
        return freePromptLines(state.viewWidth)
    return None


## ---- the lists of `Activity`: made from the rows of the sessions the list read gave ----

## The sessions that are active, in the order of the list, and those that have just ended, by the phase the list gave each.
## `Active Sessions` holds every session this console has not seen closed, another host's `unknown-foreign` among them: its row says closed, and its state is what the list is ruled by.
def activeSessionRows(state, path):
    held = sessionRowsHeld(state)
    if held is None:
        return None
    return [lingering(one) for one in held
            if one["session"]["phase"] != "closed" or one["session"]["state"] == "unknown-foreign"]


## The row as the active list draws it: a session that has ended is dim and its tail says so with its age, `ended just now` under
## a minute and `ended <age> ago` after (S7.29), so a reader sees why a closed session still stands here. The list's own row is untouched.
def lingering(row):
    if row["session"]["phase"] == "active" or row["session"]["state"] == "unknown-foreign":
        return row
    age = ageText(registryEpoch(row["session"]["stateAt"]), nowEpoch())
    return dict(row, look=DIM, tail="ended just now" if age in ("", "0m") else "ended %s ago" % age)


## The sessions that are closed: every one the list gave a phase other than `active`.
def closedSessionRows(state, path):
    ## THE LIVE LIST STANDS IN UNTIL THE WINDOW ANSWERS: the list carries the closed sessions of the store it read, and a screen that asked for
    ## the window and has not its answer yet shows them rather than nothing.
    held = closedRowsHeld(state)
    if held is None:
        held = sessionRowsHeld(state)
    if held is None:
        return None
    ## `Closed Sessions` is the sessions this console has seen closed: another host's, `unknown-foreign`, is never one of them.
    return [one for one in held if one["session"]["phase"] != "active" and one["session"]["state"] != "unknown-foreign"]


## The tokens of a session as a number, from its row of the list: the sum it gives, the `+` that ends it where some of its runs
## are not counted in left off. None where the list gave no figure.
def tokensNumber(row):
    value = row["session"].get("tokens", "")
    value = value[:-1] if value.endswith("+") else value
    return int(value) if value.isdigit() else None


## The sessions whose tokens are known, the ones that ate most first; those with equal tokens keep the order of the list.
def topTokenRows(state, path):
    held = sessionRowsHeld(state)
    if held is None:
        return None
    pairs = [(tokensNumber(one), one) for one in held]
    return [one for number, one in sorted((pair for pair in pairs if pair[0] is not None), key=lambda pair: -pair[0])]


## The agents of every session that a test says to keep, in the order of the sessions, each by its member and the session it works
## in. Its id is the id of its run, or where it has none the session it is in and the place it stands in there.
def agentRows(state, keep, held=None):
    if held is None:
        held = sessionRowsHeld(state)
    if held is None:
        return None
    rows = []
    for one in held:
        for index, run in enumerate(one["session"]["runs"]):
            if keep(run):
                row = participantRow(run, run["spawn"] if run["spawn"] != "-" else "-%s.%d" % (run["session"], index), "%s  %s" % (run["member"], one["label"]))
                row["inSession"] = one["label"]
                rows.append(row)
    return rows


## The states of a run that has ended. A run carries no phase: the list's phase is a session's.
RUN_CLOSED_STATES = (SESSION_FINISHED, "failed")


## The agents that work: the runs that are not closed (finished or failed) and do not sit in a Wait. One that sits in a Wait is in `Waiting Agents`, and no run
## is in both lists. One that handed back shows its state, parked, here.
def activeAgentRows(state, path):
    return agentRows(state, lambda run: run["state"] not in RUN_CLOSED_STATES and run["activity"] != "waiting")


## The agents that sit in a Wait now: the runs that are alive and wait.
def waitingAgentRows(state, path):
    return agentRows(state, lambda run: run["activity"] == "waiting")


## The agents that are closed: the runs that are finished or failed.
def closedAgentRows(state, path):
    return agentRows(state, lambda run: run["state"] in RUN_CLOSED_STATES, closedRowsHeld(state) if closedRowsHeld(state) is not None else sessionRowsHeld(state))


## The participants of the session the level at that path is: its agents, in the order of its runs. The session is found among
## the sessions of the list read (the sessions of a member are there too), and where it is not there, among the rows of the list the
## level was entered from. None until one of them has been read.
def participantRows(state, path):
    ## THE SESSION IS THE ONE THE LEVEL ABOVE LISTS, and no other: a lookup by id among every session read anywhere made this list depend on a read some
    ## other part of the screen had made, so a tree that lists live sessions showed the runs of a whole history it never asked for.
    found = None
    for one in listedRows(state, path[:-1]) or ():
        if one["id"] == path[-1] and one.get("session"):
            found = one
            break
    ## A LEVEL REACHED WITHOUT ITS LIST READ, as a path jumps straight into it, takes the session from the store the screen keeps: the rows of the level above
    ## it were never asked for, and the pane would be empty.
    ## A FOLDER ENTERED BY ITS PATH HAS ITS SESSION ONE LEVEL HIGHER: the parent is the session's own folder, whose list is the agents, and the session
    ## row that carries the runs stands in the section's list, named by the folder above this one.
    if found is None and len(path) >= 2:
        for one in listedRows(state, path[:-2]) or ():
            if one["id"] == path[-2] and one.get("session"):
                found = one
                break
    if found is None:
        found = sessionRowOf(state, path[-1])
    if found is None:
        return None if listedRows(state, path[:-1]) is None else []
    ## EVERY run of the session is one of its agents, spawned or not.
    return [participantRow(run, run["spawn"] if run["spawn"] != "-" else "-%d" % index, run["member"])
            for index, run in enumerate(found["session"]["runs"])]


## ---- the folder of a participant: `CheckList`, `Transcript`, `Permissions` ----

## What a participant of a session holds, in its order: the id of each item, what it shows as, the kind of its row, and whether Enter
## dives into it. The id of the check list ends in `.md`, since the text it shows is Markdown and is known by that (markdownShown).
PARTICIPANT_ITEMS = (("checklist.md", "CheckList", "checklist", False), ("transcript", "Transcript", "transcript", False),
                     ("permissions", "Permissions", "grants", True))


## The levels, as the registries name them, that are the folder of a participant: below a session of each of the lists of sessions
## of `Activity` and of a member, and in each of the lists of agents.
def participantFolderLevels():
    found = [pluginLevel("activity", name + "/*/*") for name, label, function in ACTIVITY_SESSION_LISTS]
    found += [pluginLevel("activity", name + "/*") for name, label, function in ACTIVITY_AGENT_LISTS]
    found.append(pluginLevel("team", memberFolderLevel("member-sessions", "*/*")))
    return [level for level in found if level]


## The path of the folder of the participant that the level at that path is or lies in (its `Permissions`), or None.
def participantFolderOf(state, path):
    pattern = levelPattern(path)
    folders = participantFolderLevels()
    if pattern in folders:
        return list(path)
    if pattern.endswith("/permissions") and pattern[:-len("/permissions")] in folders:
        return list(path[:-1])
    return None


## The run of the participant whose folder is at that path: its row is in the list above it. None where there is none.
def participantRunAt(state, folder):
    folder = participantFolderOf(state, folder)
    for one in (listedRows(state, folder[:-1]) if folder else None) or ():
        if one["id"] == folder[-1] and one.get("run"):
            return one["run"]
    return None


## What the reads of a participant's folder are made by, as the words of an operation ({session}, {member} and {run}), and nothing
## at a level that is no participant's.
def participantValues(state, path):
    run = participantRunAt(state, path)
    return {"session": run["session"], "member": run["member"], "run": run["spawn"]} if run else {}


## ---- the plugin: `Activity` ----

## The lists `Activity` holds besides `Launchpad`, in their order: the id, what it shows as, and the function that gives its rows
## from the sessions of the list read (derived).
ACTIVITY_SESSION_LISTS = (
    ("active-sessions", "Active Sessions", "activeSessionRows"),
    ("closed-sessions", "Closed Sessions", "closedSessionRows"),
    ("top-tokens", "Top Tokens", "topTokenRows"),
)
ACTIVITY_AGENT_LISTS = (
    ("active-agents", "Active Agents", "activeAgentRows"),
    ("waiting-agents", "Waiting Agents", "waitingAgentRows"),
    ("closed-agents", "Closed Agents", "closedAgentRows"),
)
## The reads of a participant, by the id of its run: a session read of that one run, the transcript of that run, and the grants that apply to
## its member in its session (`--list-permissions --member --session-id`: the floor and standing grants, and the session, task and once
## grants of that session's own stores, not what the member holds in any other). {run}, {session} and {member} are the values of participantValues.
PARTICIPANT_READS = {
    "checklist": {"operation": ["--manager-session-checklist-read", "--session-id", "{session}", "{member}"], "participant": True},
    "transcript": {"operation": ["--manager-session-read", "--session-id", "{run}", "--run"], "rows": "session-read", "participant": True},
    "transcript-feed": {"operation": ["--manager-session-transcript-read", "--session-id", "{run}", "--run"],
                        "log": ["--log"], "rows": "transcript", "participant": True},
    "permissions": {"operation": ["--list-permissions", "--member", "{member}", "--session-id", "{session}"], "rows": "session-grants"},
}


## What a level whose rows are participants declares, and what its participants' folders do: the summary of a participant, the read
## of one run, and for the folder of each the items it holds, their reads and which of them show Markdown (`CheckList`).
## `tree` is where it is put: what the plugin declares, by the keys of its declaration.
def activityParticipants(tree, level):
    folder = level + "/*"
    tree["participants"].append(level)
    tree["folders"].append(folder)
    tree["focus"][level] = "sessionsFocus"
    tree["reads"]["view:%s:record" % level] = {"operation": ["--manager-session-read", "--session-id", "{id}", "--run"],
                                               "rows": "session-read", "needs": "run"}
    tree["rows"][folder] = PARTICIPANT_ITEMS
    tree["focus"][folder] = "participantFocus"
    tree["reads"]["view:%s:checklist" % folder] = PARTICIPANT_READS["checklist"]
    tree["reads"]["view:%s:transcript" % folder] = PARTICIPANT_READS["transcript"]
    tree["reads"]["feed:%s:transcript" % folder] = PARTICIPANT_READS["transcript-feed"]
    tree["reads"]["list:%s/permissions" % folder] = PARTICIPANT_READS["permissions"]
    tree["derived"][folder + "/permissions"] = "memberGrantRows"
    tree["focus"][folder + "/permissions"] = "grantsFocus"
    tree["summaries"][folder + "/permissions"] = {"lines": "grantsSummary"}
    tree["markdown"].append("%s:checklist" % folder)


## The plugin's declaration of its levels, from the lists above.
def activityTree():
    tree = {"rows": {"activity": tuple((name, label, "sessions", True) for name, label, function in ACTIVITY_SESSION_LISTS)
                     + tuple((name, label, "agents", True) for name, label, function in ACTIVITY_AGENT_LISTS)},
            "summaries": {"activity": {"lines": "activitySummary", "counted": ("running", "waiting", "unclosed")}},
            "focus": {}, "derived": {},
            "reads": {
                ## THE SESSIONS THE TEAM HAS NOW, from the live blocks alone: one file a session whose thread runs, and never a
                ## closed session's store. It is what every list of this root is made of.
                "list:activity": {"operation": ["--manager-session-active-list"], "rows": "sessions", "kind": "sessions", "always": True},
                ## THE SESSIONS THAT CLOSED, as a page of the append-only index: its own kind and its own key, so it costs its
                ## window whatever the history holds, and its answer lands beside the live rows instead of replacing them.
                "list:activity/closed-sessions": {"operation": ["--manager-session-closed-list"], "rows": "closed-sessions", "kind": "closed-sessions",
                                              ## a page of an append-only index changes when a session closes: it is made once and held
                                              "period": 300},
                ## What the kill of a session, and of one agent, would do, and nothing is done: the rows of the kill itself, each with what
                ## would become of it (KILL_ROWS). Read when the confirmation of that kill opens, and once more when it is confirmed
                ## (submitKill), by the id it names, as a kind of its own; never on the period, so what the confirmation says does not
                ## change under the word typed into it.
                "plan:kill:session": {"operation": ["--manager-session-kill", "--session-id", "{id}", "--plan"], "rows": "kill", "kind": "plan", "once": True},
                "plan:kill:run": {"operation": ["--manager-session-kill", "--session-id", "{id}", "--run", "--plan"], "rows": "kill", "kind": "plan", "once": True},
            },
            "participants": [], "folders": [], "sessions": [], "agents": [], "markdown": []}
    for name, label, function in ACTIVITY_SESSION_LISTS:
        level = "activity/" + name
        tree["sessions"].append(level)
        tree["derived"][level] = function
        tree["focus"][level] = "sessionsFocus"
        tree["summaries"][level] = {"lines": "sessionsSummary"}
        ## CLOSED SESSIONS AND CLOSED AGENTS read the window of the index, where a closed session's runs are. The lists made of
        ## the live sessions read the live blocks alone. `Top Tokens` reads the live figure, as its own row says.
        if name in ("closed-sessions",):
            ## THE CLOSED LISTS READ THE CLOSED WINDOW ITSELF: its key under the level's own name, so the read is wanted and started where the
            ## level is shown.
            tree["reads"]["list:" + level] = {"operation": ["--manager-session-closed-list"], "rows": "closed-sessions", "kind": "closed-sessions"}
        else:
            tree["reads"]["list:" + level] = {"from": "list:activity"}
        ## A session shows its facts, as read of that one session.
        tree["reads"]["view:%s:record" % level] = {"operation": ["--manager-session-read", "--session-id", "{id}"], "rows": "session-read", "needs": "session"}
        tree["derived"][level + "/*"] = "participantRows"
        tree["reads"]["list:%s/*" % level] = tree["reads"]["list:" + level]
        activityParticipants(tree, level + "/*")
    for name, label, function in ACTIVITY_AGENT_LISTS:
        level = "activity/" + name
        tree["agents"].append(level)
        tree["derived"][level] = function
        tree["summaries"][level] = {"lines": "agentsSummary"}
        ## CLOSED AGENTS reads the closed page, where its sessions' runs are. The rest read the live sessions, and no run of a
        ## closed session is waiting or working.
        if name == "closed-agents":
            tree["reads"]["list:" + level] = {"from": "list:activity/closed-sessions"}
        else:
            tree["reads"]["list:" + level] = {"from": "list:activity"}
        activityParticipants(tree, level)
    return tree


## Where the one line the root's pane prints stands: what `--manager-session-summary` answered, kept as the numbers of that page.
ACTIVITY_STATE_OF = "activity:state"


## What `Activity` holds, for the left pane while the root is selected: the table of its six subsections, which is the page the other roots draw, and then
## what is alive in the team at this moment -- the sessions open, the agents running and waiting, and the newest of them. Dead history is storage, not a number
## of this page: the rows the retention keeps say nothing about the team now.
def activitySummary(state, path, row, form):
    rows = [[label, FOLDER_WORDS.get(folderId, "-")] for folderId, label, kind, dive in fixedRowsShown(state, path)]
    held = [one for one in sessionRowsHeld(state) or () if one.get("session") and one["session"]["phase"] == "active"]
    agents = [run for one in held for run in one["session"]["runs"]]
    running = len([run for run in agents if run.get("live") == "running"])
    waiting = len([run for run in agents if run["state"] == "waiting"])
    if held or running or waiting:
        rows += [["", ""],
                 ["STATE", ""],
                 ["Open sessions", "%d" % len(held)],
                 ["Agents", "%d running, %d waiting" % (running, waiting)],
                 ["Newest session", held[0]["label"] if held else "-"]]
    looks = [[None, None] for one in rows]
    if held or running or waiting:
        looks[len(rows) - 5] = [BOLD, None]
    return tableSummaryLines(state, ("FOLDER", "WHAT"), rows, ("key", "text"), looks=looks)


## The levels of the `activity-state` read: the one line `--manager-session-summary` printed, as the numbers the root's pane prints.
def activityStateLevels(readKey, level, text):
    for line in text.splitlines():
        fields = line.split("|")
        if len(fields) == 4 and all(field.isdigit() for field in fields[:3]):
            return {ACTIVITY_STATE_OF: [{"open": int(fields[0]), "running": int(fields[1]), "waiting": int(fields[2]),
                                          "newest": fields[3]}]}
    return {ACTIVITY_STATE_OF: []}


ROW_FORMS["activity-state"] = {"parse": activityStateLevels}


ACTIVITY_TREE = activityTree()

## The places whose rows a command of a session or of an agent acts on, and those of the modes of the left window: a session of
## a list of sessions (and the control thread, which only a session has), a participant of a session, an agent of a list of agents;
## and the `Transcript` of a participant, whose modes are the log and the raw log.
ACTIVITY_ACTS = ACTIVITY_TREE["sessions"] + ACTIVITY_TREE["participants"] + ACTIVITY_TREE["agents"]


def activityActs(**more):
    return dict(more, views=tuple(ACTIVITY_ACTS), on=tuple("%s:record" % level for level in ACTIVITY_ACTS))


def activityMode(**more):
    return dict(more, views=tuple(ACTIVITY_TREE["folders"]), on=tuple("%s:transcript" % level for level in ACTIVITY_TREE["folders"]))


registerPlugin({
    "name": "activity",
    "apps": ("agents",),
    "mount": "magic-team",
    "root": {"id": "activity", "label": "Activity", "go": "Acti~v~ity", "group": "team"},
    ## The rows a level always holds, ahead of the rows its operation gives.
    "rows": ACTIVITY_TREE["rows"],
    "focus": ACTIVITY_TREE["focus"],
    "summaries": ACTIVITY_TREE["summaries"],
    "derived": ACTIVITY_TREE["derived"],
    "reads": ACTIVITY_TREE["reads"],
    "commands": (
        {"name": "unstarted", "keys": ("ENTER",),
         "views": ("launch",), "for": "a routine that cannot be started", "on": ("launch:record",), "only": True, "tells": True, "does": ("action", "unstarted")},
        {"name": "launch", "keys": ("ENTER",), "menu": ("session", 2), "label": "Start the ro~u~tine", "status": "Start", "window": "list",
         "views": ("launch",), "for": "a routine", "on": ("launch:record",), "only": True, "does": ("action", "launch"), "calls": ("launch",)},
        activityActs(name="kill", keys=("k",), menu=("session", 1), label="~K~ill", status="Kill", after="colours",
                     **{"for": "a session or an agent", "does": ("action", "kill"), "calls": ("kill:session", "kill:run")}),
        {"name": "control", "keys": ("c",), "menu": ("session", 1), "label": "~C~ontrol thread", "status": "Control", "after": "colours",
         "views": tuple(ACTIVITY_TREE["sessions"]), "for": "a session", "asks": True, "on": tuple("%s:record" % level for level in ACTIVITY_TREE["sessions"]),
         "does": ("action", "control"), "calls": ("control",)},
        activityActs(name="pause", keys=("p",), menu=("session", 3), label="~P~ause", after="colours", **{"for": "a session or an agent", "does": ("action", "pause")}),
        activityActs(name="resume", keys=("r",), menu=("session", 3), label="~R~esume", after="colours", **{"for": "a session or an agent", "does": ("action", "resume")}),
        activityActs(name="stop", keys=("s",), menu=("session", 3), label="~S~top", after="colours", **{"for": "a session or an agent", "does": ("action", "stop")}),
        activityActs(name="restart", keys=("R",), menu=("session", 3), label="Res~t~art", after="colours", **{"for": "a session or an agent", "does": ("action", "restart")}),
        activityMode(name="mode", keys=("v",), menu=("view", 4), label="Ne~x~t mode of the left window", after="colours", **{"for": "a transcript", "does": ("mode", "")}),
        ## the summary and the raw mode are those of a Markdown text too: the places of the Markdown view are added to theirs
        activityMode(name="mode-summary", keys=("b",), menu=("view", 4), label="Su~m~mary", status="Summary", after="colours",
                     **{"for": "a transcript or a Markdown text", "with": (("markdown", "on"), ("markdown", "help")), "does": ("mode", "summary")}),
        activityMode(name="mode-log", keys=("l",), menu=("view", 4), label="~L~og", status="Log", after="colours", **{"for": "a transcript", "does": ("mode", "log")}),
        activityMode(name="mode-raw", keys=("g",), menu=("view", 4), label="Ra~w~ log", status="Raw log", after="colours",
                     **{"for": "a transcript or a Markdown text", "with": (("markdown", "on"), ("markdown", "help")), "does": ("mode", "raw")}),
    ),
    ## the lists of `Activity` are made, whole, of the one read of the sessions: the key that takes all or only the active has nothing to take there
    "integrates": {"markdown": {"on": tuple(ACTIVITY_TREE["markdown"])},
                   "list": {"unfiltered": tuple("activity/" + name for name, label, function in ACTIVITY_SESSION_LISTS + ACTIVITY_AGENT_LISTS)}},
})


## The levels of the `routines` read: registered with the list, so the list asks the read’s form rather than naming this parser.
def routinesLevels(readKey, level, text):
    return {level: parseRoutineRows(text)}


ROW_FORMS["routines"] = {"parse": routinesLevels}


## The levels of the `sessions` read: registered with the list, so the list asks the form rather than naming this parser.
def sessionsLevels(readKey, level, text):
    return parseSessionLevels(text)


ROW_FORMS["sessions"] = {"parse": sessionsLevels}


## The levels of the `closed-sessions` read: the same row form as the live sessions, kept under its own key, so a page of the
## closed window lands beside the live rows rather than in their place.
def closedSessionsLevels(readKey, level, text):
    return parseClosedLevels(text)


ROW_FORMS["closed-sessions"] = {"parse": closedSessionsLevels}
