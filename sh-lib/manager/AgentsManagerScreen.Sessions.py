##
## AgentsManagerScreen.Sessions.py -- the root Sessions (Activity): the sessions, their agents, Launchpad, and the kill, the control and the start.
## A part of the manager screen (LocalManagerScreen.py of `myx.distro-.local`): that file executes it, in its own namespace and in the
## order of its PARTS, and it is never run by itself.
##

## ---- the sessions and their agents ----

## A date of the registry for the left pane, with how long ago it was.
def registryDate(value):
    age = ageText(registryEpoch(value), nowEpoch())
    return unspaced(value) + (" (%s ago)" % age if age else "")


## A run of the session was refused for the provider's API usage limit.
MARK_LIMIT = "⏳"

## A run of the session was refused at all; shown ahead of MARK_LIMIT where both apply.
MARK_REFUSED = "⛔"

## The label of a session's row: its title, and after it the chapter it is in where it has one.
def titledLabel(title, chapter):
    return title + " — " + chapter if chapter else title


## The session rows and their run rows, in the order given; the fields are in AgentsManagerSessionRows.awk.
def parseSessionRows(text):
    rows = []
    sessions = {}
    for line in text.splitlines():
        fields = line.split("\t")
        if fields[0] == "session" and len(fields) >= 8:
            ## a row printed before the phase column says its state: one in flight is active
            session = {"id": fields[1], "name": unspaced(fields[2]), "state": fields[3], "started": fields[4],
                       "stateAt": fields[5], "count": fields[6], "tally": fields[7], "runs": [], "lone": False,
                       "usageLimit": fields[12] if len(fields) >= 13 else "-",
                       "refused": fields[13] if len(fields) >= 14 else "-",
                       "chapter": unspaced(fields[14]) if len(fields) >= 15 else "",
                       "phase": fields[15] if len(fields) >= 16 else ("active" if fields[3] in ("running", "busy", "starting", "waiting", "ready", "paused", "awaiting-review", "unknown-foreign") else "closed")}
            session["stored"], session["storedAt"], session["control"] = fields[8:11] if len(fields) >= 11 else ("-", "-", "-")
            row = newRow(fields[1], titledLabel(session["name"] or fields[1], session["chapter"]), "record", True, fields)
            row["session"] = session
            row["tail"] = ((MARK_REFUSED + " " if session["refused"] != "-" else "") + (MARK_LIMIT + " " if session["usageLimit"] != "-" else "")
                           + (MARK_GONE + " " if session["control"] == "gone" else "") + session["state"])
            row["look"] = BOLD if session["state"] == "running" else PLAIN
            if len(fields) >= 12:
                session["tokens"] = fields[11]
                row["wide"] = tokensShort(fields[11])
            sessions[fields[1]] = row
            rows.append(row)
        elif fields[0] == "run" and len(fields) >= 12 and fields[1] in sessions:
            sessions[fields[1]]["session"]["runs"].append({
                "session": fields[1], "spawn": fields[2], "member": fields[3], "status": fields[4],
                "live": fields[5], "state": fields[6], "started": fields[7], "resolved": fields[8],
                "host": fields[9], "workspace": fields[10], "activity": fields[11]})
        elif fields[0] == "pause" and len(fields) >= 2 and fields[1] in sessions:
            sessions[fields[1]]["session"]["pauseSet"] = True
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


## The key the closed window is kept under, from `--manager-session-closed-list`, in the live list's row form.
CLOSED_OF = "closed-sessions"


## A run as a list row; it is a folder only where it has an id of its own.
def participantRow(run, rowId, label):
    row = newRow(rowId, label, "record", run["spawn"] != "-")
    row["run"] = run
    row["tail"] = run["state"]
    row["look"] = BOLD if run["live"] == "running" else PLAIN
    return row


## A row's token total in short form, keeping the `+` that says some runs are not counted.
def tokensShort(value):
    more = "+" if value.endswith("+") else ""
    return shortCount(value[:len(value) - len(more)]) + more


## A moment as a store keeps it, in seconds: the epoch its marks carry, or an ISO stamp. None where neither.
def shortEpoch(epochValue):
    if epochValue.isdigit():
        return float(epochValue)
    return isoEpoch(epochValue)


## What a run does now, from its activity mark; empty with no mark, since a dead process's word is no answer.
def activityText(store):
    markWord = (store or {}).get("activity", "-")
    if markWord in ("", "-", None):
        return ""
    ageWord = ageText(shortEpoch(store.get("activityAt", "-")), nowEpoch())
    return unspaced(markWord) + (", round " + store["round"] if store.get("round", "-") not in ("", "-") else "") + (", %s ago" % ageWord if ageWord else "")


## How long ago a run last called a tool, from the last line of its feed that was one. Empty where its feed holds none.
def toolAgeText(run):
    ageWord = ageText(isoEpoch((run.get("tool") or "").split(" ", 1)[0]), nowEpoch())
    return "%s ago" % ageWord if ageWord else ""


## What a running run waits on, and for how long while it sits in a Wait.
def waitingText(run, store):
    store = store or {}
    sources = store.get("waits", "") if run["live"] == "running" else ""
    if not sources:
        return ""
    if run.get("activity") != "waiting":
        return sources
    ageWord = ageText(shortEpoch(store.get("waitAt", "-")), nowEpoch()) or ageText(isoEpoch(store.get("milestoneAt", "")), nowEpoch())
    return sources + (" for " + ageWord if ageWord else "")


## The usage-limit wording while it holds: a run gone on past its flag drops it, or a live session reads as a hang.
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
    ## No dated flag keeps the row's wording; dated flags all passed drop it.
    if latestFlag is None:
        return "" if anyDated else wording
    return wording + ", set " + registryDate(time.strftime("%Y-%m-%d_%H:%M_%z", time.localtime(latestFlag)))


## The newest events of a run; a live run with none says so, since silence reads as a hang.
def eventLines(run, info, width):
    if not info:
        return []
    events = (info.get("events") or {}).get(run["spawn"]) or []
    lines = []
    for event in events[-5:]:
        moment = isoEpoch(event.split(" ", 1)[0])
        ageWord = ageText(moment, nowEpoch())
        lines.extend(wrapToCells(" " + (time.strftime("%H:%M:%S", time.localtime(moment)) if moment is not None else "") + " "
                                 + (event.split(" ", 1)[1] if " " in event else event) + (", %s ago" % ageWord if ageWord else ""), max(10, width - 1)))
    if not events and run["live"] == "running":
        lines.extend(wrapToCells(" %s kept no events." % unspaced(run["member"]), max(10, width - 1)))
    return lines


## The left pane of a session, from its row and, once read, from the read of that session (info).
def sessionLines(session, width, info=None, wrap=True):
    ## the stored state comes from the read of the session where it has come, else from the list's row
    controlTold = (info or {}).get("control") or {"stored": session.get("stored", "-"), "storedAt": session.get("storedAt", "-"),
                                                  "control": session.get("control", "-"), "pid": "-"}
    control = "-"
    if controlTold["control"] != "-" or controlTold["stored"] != "-":
        control = controlTold["control"] + (", pid " + controlTold["pid"] if controlTold["control"] == "alive" and controlTold["pid"] != "-" else "") + "; stored " + controlTold["stored"]
        if controlTold["stored"] != "-" and controlTold["storedAt"] != "-":
            control += ", set " + registryDate(controlTold["storedAt"])
    ## the token total: the figures, `total` or `so far`, and the runs not counted
    tokens, tokensSaid = (info or {}).get("tokens"), ""
    if tokens:
        tokensLeft = ", %s run%s not counted" % (tokens["unknown"], "" if tokens["unknown"] == "1" else "s") if tokens["unknown"] not in ("", "0", "-") else ""
        tokensSaid = "not known" + tokensLeft if tokens["summed"] in ("", "0", "-") else "in %s, cache read %s, cache write %s, out %s, %s%s" % (
            shortCount(tokens["in"]), shortCount(tokens["cacheRead"]), shortCount(tokens["cacheWrite"]), shortCount(tokens["out"]),
            {"final": "total", "so-far": "so far"}.get(tokens["total"], tokens["total"]), tokensLeft)
    lines = [looked(session["name"] or ("one lone run with no name" if session["lone"] else session["id"]), BOLD)]
    pairs = [
        ("state", session["state"], stateLook(session["state"])),
        ("chapter", session.get("chapter", "")),
        ("pause", "set, and no run holds yet" if session.get("pauseSet") and session["state"] != "paused" else ""),
        ("control", control, stateLook(control.partition(";")[0])),
        ("started", registryDate(session["started"])),
        ("ended", registryDate(session["stateAt"])),
        ("tokens", tokensSaid),
    ]
    ## The usage-limit flag stands under the facts of its session.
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
    ## launched, and no run of it kept an event or a CheckList: one sentence, in place of a missing CheckList a member
    neverBegan = session["state"] == "starting" and info is not None and not any((info.get("events") or {}).values()) and not any((info.get("checklists") or {}).values())
    if neverBegan:
        lines.extend(wrapToCells("This session was launched and has not begun: nothing was said or done in it.", max(10, width - 1)))
    if runs:
        ## each state in its colour; a column empty for every run is left out
        agentWords = [[column[1](run, run.get("store") or {}) for column in AGENT_COLUMNS] for run in runs]
        shownColumns = [index for index, column in enumerate(AGENT_COLUMNS) if any(line[index] for line in agentWords)]
        tableHead, tableBlocks = paneTable([AGENT_COLUMNS[index][0] for index in shownColumns], [[line[index] or "-" for index in shownColumns] for line in agentWords],
                                           max(10, width - 1), wrap=wrap, kinds=[AGENT_COLUMNS[index][2] for index in shownColumns],
                                           looks=[[stateLook(line[index]) if AGENT_COLUMNS[index][0] == "STATE" else None for index in shownColumns] for line in agentWords])
        lines.extend(headingLines("Agents") + tableHead + [line for block in tableBlocks for line in block])
    lines.extend(dispatchLines(dispatch, width))
    ## THE CHECKLIST OF EACH MEMBER THAT KEPT ONE: what is done, being done and still to do, at a glance.
    for member, items in sorted(((info or {}).get("checklists") or {}).items()):
        lines.extend(headingLines("CheckList of " + member))
        for item in items:
            lines.extend(wrapToCells(item, max(10, width - 1)))
    lines.extend([""] + factLines([("session", session["id"])], width))
    ## A member with no CheckList says so, after the id: a section left out reads as a hang.
    for member in (sorted(set(unspaced(run["member"]) for run in runs)) if info is not None and not neverBegan else ()):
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


## Table columns: title, a run's word for it, paneTable kind.
AGENT_COLUMNS = (
    ("MEMBER", lambda run, store: run["member"], "key"),
    ("STATE", lambda run, store: run["state"], "enum"),
    ("SINCE", lambda run, store: unspaced(run["started"]) if run["resolved"] == "-" else "until " + unspaced(run["resolved"]), "text"),
    ("TOKENS", lambda run, store: shortCount(str(sum(int(store[name]) for name in ("in", "cacheRead", "cacheWrite", "out"))))
     if all(store.get(name, "").isdigit() for name in ("in", "cacheRead", "cacheWrite", "out")) else "", "text"),
    ("CLI", lambda run, store: (run.get("headers") or {}).get("cli", ""), "enum"),
    ("MODEL", lambda run, store: unspaced(store.get("model", "-")), "text"),
)


def dispatchLines(dispatch, width):
    if not dispatch or dispatch["founder"] == "no-record" or not dispatch["description"].strip():
        return []
    lines = headingLines("Dispatch")
    for paragraph in dispatch["description"].split("\n"):
        lines.extend(wrapToCells(paragraph, max(10, width - 1)) if paragraph.strip() else [""])
    return lines


## The left pane of one agent, from its row and, once read, its run (info); a limit drops the last lines.
def runLines(run, width, info=None, limit=0):
    told = info["bySpawn"].get(run["spawn"]) if info else None
    store = told["store"] if told and told["store"] else {}
    headers = told["headers"] if told else {}
    run = told or run
    asks = [one for one in store.get("asks", "-").split(",") if one and one != "-"]
    milestoneAge = ageText(isoEpoch(store.get("milestoneAt", "")), nowEpoch())
    toolAge = toolAgeText(run)
    endedAt = registryEpoch(run["resolved"])
    lines = factLines([
        ("state", run["state"], stateLook(run["state"])),
        ("death", run.get("reason", "")),
        ("status", unspaced(run["status"])),
        ("process", unspaced(run["live"])),
        ("started", registryDate(run["started"])),
        ("ended", registryDate(run["resolved"])),
        ("took", ageText(registryEpoch(run["started"]), endedAt) if endedAt else ""),
        ("waits on", waitingText(run, store)),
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


## The values of one field over the runs of a session, each once, `-` where no run names one.
def runsValues(runs, field):
    return ", ".join(dict.fromkeys(run[field] for run in runs if run[field] != "-")) or "-"


## The summary of a list of sessions, the root of `Activity` among them; None until the list has answered.
def sessionsSummary(state, path, row, form):
    rows = listedRows(state, path)
    if rows is None:
        return None
    held = [one for one in rows if one.get("session")]
    if not held:
        return ["No sessions."]
    now = nowEpoch()
    ## a column no session has a word for is left out, as in the table of the agents
    places = [(head, field) for head, field in (("WORKSPACE", "workspace"), ("MACHINE", "host"))
              if any(runsValues(one["session"]["runs"], field) != "-" for one in held)]
    return tableSummaryLines(state, ("SESSION", "STATE", "AGE", "AGENTS", "TOKENS", "MEMBERS") + tuple(head for head, field in places), [
        [one["label"], one["tail"], ageText(registryEpoch(one["session"]["started"]), now) or "-", one["session"]["count"],
         tokensShort(one["session"]["tokens"]) if one["session"].get("tokens") else "-",
         ", ".join(dict.fromkeys(run["member"] for run in one["session"]["runs"])) or "-"]
        + [runsValues(one["session"]["runs"], field) for head, field in places] for one in held],
        ("key", "enum") + ("text",) * (4 + len(places)), looks=[[None, stateLook(one["tail"])] + [None] * (4 + len(places)) for one in held])


## The summary of a list of agents; None until the sessions list has answered.
def agentsSummary(state, path, row, form):
    rows = listedRows(state, path)
    if rows is None:
        return None
    held = [one for one in rows if one.get("run")]
    if not held:
        return ["No agents."]
    now = nowEpoch()
    ## the columns of an end are left out where no run has one
    ends = [registryEpoch(one["run"]["resolved"]) for one in held]
    endHeads = ("ENDED", "TOOK") if any(ends) else ()
    rows = []
    for one, endedAt in zip(held, ends):
        startedAt = registryEpoch(one["run"]["started"])
        endAge = ageText(endedAt, now)
        rows.append([one["run"]["member"], one["tail"], one["inSession"], ageText(startedAt, now) or "-"]
                    + [endAge + " ago" if endAge else "-", ageText(startedAt, endedAt) or "-" if endedAt else "-"][:len(endHeads)])
    return tableSummaryLines(state, ("AGENT", "STATE", "SESSION", "AGE") + endHeads, rows, ("key", "enum") + ("text",) * (2 + len(endHeads)),
                             looks=[[None, stateLook(one["tail"])] + [None] * (2 + len(endHeads)) for one in held])


## ---- the routines to start by hand: `Launchpad` ----

ROUTINE_SUFFIX = ".routine.md"


## Startable only with members named: `not-startable` for that cause alone.
def routineAsksMembers(routine):
    return routine["start"] == "not-startable" and routine.get("needs") == "members"


## `--manager-routine-list` rows; the row id is owner and selector, since two folders may hold one file name.
def parseRoutineRows(text):
    rows = []
    for line in text.splitlines():
        fields = line.split("\t")
        if fields[0] != "routine" or len(fields) < 9:
            continue
        routine = {"selector": fields[1], "owner": fields[2], "start": fields[3], "executors": unspaced(fields[4]),
                   "session": unspaced(fields[5]), "title": unspaced(fields[7]), "reason": unspaced(fields[8])}
        routine["label"] = label = fields[1][:-len(ROUTINE_SUFFIX)] if fields[1].endswith(ROUTINE_SUFFIX) else fields[1]
        ## a session's default name: the label without its owner prefix
        routine["name"] = label[len(fields[2]) + 1:] if fields[2] and label.startswith(fields[2] + ".") and len(label) > len(fields[2]) + 1 else label
        routine["needs"] = fields[9] if len(fields) > 9 else "-"
        row = newRow(fields[2] + "/" + fields[1], routine["label"], "record", False, fields)
        row["routine"] = routine
        if routineAsksMembers(routine):
            row["tail"] = "members"
        elif routine["start"] != "startable":
            row["tail"] = routine["start"]
            row["look"] = DIM
        rows.append(row)
    return rows


def routineStart(routine):
    return "members" if routineAsksMembers(routine) else routine["start"]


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


## The summary of `Launchpad`: counts and the table of routines; None until read.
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
    for row in state.rows.get(SESSIONS_OF) or ():
        if row["id"] == sessionId and row.get("session"):
            return row
    return None


## What `k` acts on: a session with all its live runs, or one agent; None elsewhere.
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


## `k` fits an unfinished session, live or not, since its kill finishes it, and a live agent.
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


## Outcome words of a `kill` row, shown and counted under; an unlisted one shows as printed.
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


## A count as the operation gives it, with its word, in the plural where it is not one.
def countWords(count, word):
    return "%s %s" % (count, word if str(count) == "1" else word + "s")


## The plan read of a target: its READS key, and its words or None.
def killPlanRead(state, target):
    key = "plan:kill:" + target["kind"]
    return key, readWords(READS[key], state, {"id": target["id"]}, False) if READS.get(key) else None


## The confirmation lines of a plan, at most KILL_SHOWN rows of a sort.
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


## Refreshes the open kill dialog; the plan is not re-read, so the text holds still under the typed word.
def fillKill(state, dialog):
    target = dialog["about"]["target"]
    key, words = killPlanRead(state, target)
    plan = state.plans.get(key)
    ## the read plan, or the line that says why it is not there yet
    rows, note = None, ""
    if words is None or plan is None or plan["words"] != words:
        note = "What it does besides, the questions it dismisses and the records it closes, is being read."
    elif plan["error"]:
        note = "What it does besides could not be read: %s" % plan["error"]
    elif not any(plan["rows"].values()):
        note = "What it does besides is not known: its plan printed no row."
    else:
        rows = plan["rows"]
    ## A press made while the plan was being read is honoured once it answers.
    planAnswered = words is not None and plan is not None and plan["words"] == words
    if dialog["about"].get("pressed") and planAnswered and not plan["error"] and state.dialog is dialog:
        dialog["about"]["pressed"] = False
        killAsked(state, dialog)
        closeDialog(state)
        return
    if planAnswered and plan["error"]:
        ## An unreadable plan asks for no kill: Cancel alone.
        dialog["buttons"] = [button for button in DIALOGS[dialog["name"]]["buttons"] if button[0] == "cancel"]
        dialog["controls"] = [control for control in dialog["controls"] if control["name"] == "about"]
        dialog["focus"] = 0
        dialogControl(dialog, "about")["lines"] = [
            "The %s %s" % ("session" if target["kind"] == "session" else "agent", target["label"]),
            "%s %s" % ("session" if target["kind"] == "session" else "run", target["id"]),
            "What its kill would do could not be read: %s" % plan["error"], KILL_SAYS["unreadable"]]
        return
    ## a target that lives is killed rather than closed: by the plan, else by the list's live runs
    if target["kind"] != "session":
        lives = True
    elif rows is None:
        lives = bool(target["runs"])
    elif rows["finish"]:
        lives = rows["finish"][-1]["ended"] != "0"
    else:
        lives = any(kill["outcome"] in KILL_LIVES for kill in rows["kill"])
    dialog["name"] = "kill" if lives else "close"
    declared = DIALOGS[dialog["name"]]
    dialog["buttons"] = list(declared["buttons"])
    for held, control in zip(dialog["controls"], declared["controls"]):
        held.update((field, control[field]) for field in ("label", "required") if field in control)
    dialog["title"] = "%s the session" % declared["title"] if target["kind"] == "session" else "%s the agent %s" % (declared["title"], target["label"])
    ## exactly what is ended, by which id and how; `note` stands in while the plan is unread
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
            lines.extend("  %-18s %-16s %s" % (run["member"], run["state"], unspaced(run["spawn"])) for run in alive[:KILL_SHOWN])
            if len(alive) > KILL_SHOWN:
                lines.append("  and %d more" % (len(alive) - KILL_SHOWN))
            lines.append(note)
    else:
        run = target["run"]
        lines = ["KILL the agent %s alone" % target["label"],
                 "run %s, %s" % (target["id"], run["state"]),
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
    dialogControl(dialog, "about")["lines"] = lines


## `k`: reads the plan anew and opens the confirmation.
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


## The first press kills: the plan is not re-read, and a changed plan asks for no second word.
def submitKill(state, dialog, button):
    key, words = killPlanRead(state, dialog["about"]["target"])
    if words is not None:
        plan = state.plans.get(key)
        if plan is None or plan["words"] != words:
            dialog["about"]["pressed"] = True
            return KILL_SAYS["unread"]
    killAsked(state, dialog)
    return None


## Calls the kill once, with the id the dialog named.
def killAsked(state, dialog):
    target = dialog["about"]["target"]
    askCall(state, "kill", target["id"], callWords("kill:" + target["kind"], target["id"]), None,
            {"viewKey": target["viewKey"]})
    state.notice = ("kill asked of the tooling: the %s %s" if dialog["name"] == "kill" else "close asked of the tooling: the %s %s") % (
        "session" if target["kind"] == "session" else "agent", target["label"])
    state.noticeOf = None


DIALOG_HANDLERS["kill"] = submitKill
DIALOG_HANDLERS["close"] = submitKill
DIALOG_FILLS["kill"] = fillKill
DIALOG_FILLS["close"] = fillKill


## Kill output as left-pane lines and one bottom line: the `finish` row, else a count per outcome.
def killAnswer(text, about, width):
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
        return "the kill", lines, "kill: %s ended, %s dismissed, %s closed: the session reads %s" % (
            finish["ended"], finish["dismissed"], finish["closed"], unspaced(finish["state"]))
    return "the kill", lines, "kill: " + (", ".join("%d %s" % (count, counted) for counted, count in counts) or "the operation named no run")


## The session `c` acts on: the control thread belongs to a session.
def controlTargetOf(state, row):
    if row is None or not row.get("session"):
        return None
    return row["session"] if row["session"]["id"] not in ("", "-") else None


## The hint shows for an unfinished session with no live thread; the key works on every session.
def controlFits(state, row):
    session = controlTargetOf(state, row)
    return session is not None and session.get("control") in ("gone", "none") and session["state"] != "finished"


## `c`: no confirmation, since the start ends nothing; an unanswered ask is not repeated.
def askControl(state, row):
    session = controlTargetOf(state, row)
    if session is None:
        return tell(state, "Control thread", "c: nothing to control here: c starts the control thread of a session")
    if "action:control:" + session["id"] in state.asked:
        return tell(state, "Control thread", "c: the control thread of this session is asked for already, and its answer has not come")
    askCall(state, "control", session["id"], callWords("control", session["id"]), None)
    return "control thread asked of the tooling: the session %s" % row["label"]


## Why `p` does nothing at a session: it is finished, or a pause is on it.
def pauseRefusal(state, row):
    session = controlTargetOf(state, row)
    if session is None:
        return ""
    if session["state"] == SESSION_FINISHED:
        return "this session is finished"
    return "this session is paused already" if session["state"] == "paused" or session.get("pauseSet") else ""


## Why `r` does nothing at a session: no pause is on it.
def resumeRefusal(state, row):
    session = controlTargetOf(state, row)
    return "" if session is None or session["state"] == "paused" or session.get("pauseSet") else "this session is not paused"


## `p` and `r`: no confirmation, since neither ends anything.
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


## `s`: the soft stop; no confirmation, since runs end themselves at their next Wait.
def askStop(state, row):
    target = killTargetOf(state, row)
    if target is None:
        return tell(state, "Stop", "s: nothing to stop here: s acts on a session, or on an agent of one")
    if "action:stop:" + target["id"] in state.asked:
        return tell(state, "Stop", "s: the stop of this %s is asked for already, and its answer has not come" % ("session" if target["kind"] == "session" else "agent"))
    askCall(state, "stop", target["id"], callWords("stop:" + target["kind"], target["id"]), None)
    return "stop asked of the tooling: the %s %s" % ("session" if target["kind"] == "session" else "agent", target["label"])


## `R`: restarts only what has stopped; the operation answers `live` of a running one.
def askRestart(state, row):
    target = killTargetOf(state, row)
    if target is None:
        return tell(state, "Restart", "R: nothing to restart here: R acts on a session, or on an agent of one")
    if "action:restart:" + target["id"] in state.asked:
        return tell(state, "Restart", "R: the restart of this %s is asked for already, and its answer has not come" % ("session" if target["kind"] == "session" else "agent"))
    askCall(state, "restart", target["id"], callWords("restart:" + target["kind"], target["id"]), None)
    return "restart asked of the tooling: the %s %s" % ("session" if target["kind"] == "session" else "agent", target["label"])


## Outcome words of a `control` row.
CONTROL_OUTCOMES = {
    "started": "started",
    "alive": "alive already",
    "not-needed": "not needed",
    "not-started": "not started",
}


## The `control` row as pane lines and one bottom line.
def controlAnswer(text, about, width):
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
    return "the control start", lines, "control: " + ("; ".join(said) if said else "the operation named no session")


## Enter on a `Launchpad` routine that can be started.
def askLaunch(state, row):
    routine = row.get("routine") if row else None
    if routine is None:
        return ""
    if routine["start"] != "startable" and not routineAsksMembers(routine):
        return ""
    ## The member choices of each executor entry are asked first (askRoutineSlots, Launch.py).
    return askRoutineSlots(state, row)


## Enter starts a startable routine, or one that asks for members.
def launchFits(state, row):
    return bool(row and row.get("routine") and (row["routine"]["start"] == "startable" or routineAsksMembers(row["routine"])))


## Why Enter starts no routine at that row: what the operation says of its start.
def launchRefusal(state, row):
    routine = row.get("routine") if row else None
    if routine is None:
        return ""
    return "%s is not started from here: %s" % (routine["label"], routine["reason"] or routine["start"])


## A routine Enter cannot start.
def unstartedFits(state, row):
    return bool(row and row.get("routine")) and not launchFits(state, row)


## The information dialog of an unstartable routine; no operation is called.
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


## Startable members as dialog options, one on vacation marked; None until the team list is read.
def memberOptions(state):
    if pluginLevel("team") not in state.rows:
        return None
    return [(row["member"]["name"], row["member"]["name"] + (" (on vacation)" if row["member"]["isAway"] else "")) for row in state.rows[pluginLevel("team")]
            if row.get("member") and not memberRefusal(row["member"])]


## Fills the members dialog once the team list is read.
def fillMembers(state, dialog):
    control = dialogControl(dialog, "members")
    options = memberOptions(state)
    if control["options"] or options is None:
        return
    control["options"] = options
    if not options:
        control["empty"] = "no member can be started from here"


## OK starts ONE session with every checked member; the task goes on stdin.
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


## Start of a routine; the task goes on stdin, and nothing where none was typed.
def submitRoutine(state, dialog, button):
    routine = dialog["about"]["routine"]
    name = dialogValue(dialog, "name").strip()
    task = dialogValue(dialog, "task").strip()
    askCall(state, "launch", routine["selector"], callWords("launch", routine["selector"], name),
            task + "\n" if task else None, {"name": name, "viewKey": dialog["about"]["viewKey"]})
    state.notice = "start asked of the tooling: %s, %s" % (routine["selector"], "named " + name if name else "with no name")
    state.noticeOf = None
    return None


## Opens the prompt dialog on a member, or on the default.
def openPrompt(state, who, title):
    state.answer = None
    memberChoices = memberOptions(state)
    openDialog(state, "prompt", {
        "about": {"lines": [
            "The prompt is the brief of a new session. It goes to the operation on its standard input.",
            "No secret belongs in it: a brief shows on the command line of the CLI.",
        ]},
        ## first what a prompt starts with nobody named; a member after it is started alone, in a session of its own
        "who": {"options": [("", "magic-coordinator: a new coworking session, by the default routine")] + (memberChoices or []), "value": who},
    }, {"viewKey": viewKeyOf(state), "filled": memberChoices is not None}, title)
    return ""


def fillPrompt(state, dialog):
    options = memberOptions(state)
    if dialog["about"]["filled"] or options is None:
        return
    dialog["about"]["filled"] = True
    dialogControl(dialog, "who")["options"].extend(options)


def askPrompt(state, row):
    return openPrompt(state, "", "Free prompt")


## The prompt goes on stdin, never in the arguments.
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
ACTION_FITS["pause"] = lambda state, row: not pauseRefusal(state, row)
ACTION_FITS["resume"] = lambda state, row: not resumeRefusal(state, row)
ACTION_REFUSALS["pause"] = pauseRefusal
ACTION_REFUSALS["resume"] = resumeRefusal
ACTION_FITS["launch"] = launchFits
ACTION_FITS["unstarted"] = unstartedFits
ACTION_REFUSALS["kill"] = killRefusal
ACTION_REFUSALS["launch"] = launchRefusal
ACTION_ANSWERS["kill"] = killAnswer
ACTION_ANSWERS["control"] = controlAnswer


def sessionsFocus(state, row):
    if row.get("session"):
        return sessionLines(row["session"], state.viewWidth, state.view["info"], wrap=state.wrap)
    if row.get("run"):
        return runLines(row["run"], state.viewWidth, state.view["info"])
    return None


## A participant's Transcript shows its summary unless a log mode draws the feed.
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
        return [line for text in ("A prompt typed here starts a new coworking session, opened by the coordinator, with that prompt as its brief.",
                                  "Enter opens its dialog: who runs it, the prompt, the name of the session. An empty prompt starts nothing.")
                for line in wrapToCells(text, max(10, state.viewWidth - 1))]
    return None


## ---- the lists of `Activity`: made from the rows of the sessions the list read gave ----

## Live sessions, a just-ended session in its linger and another host's `unknown-foreign` ones included.
def activeSessionRows(state, path):
    held = state.rows.get(SESSIONS_OF)
    if held is None:
        return None
    rows = []
    for one in held:
        if one["session"]["phase"] not in ("active", "ended") and one["session"]["state"] != "unknown-foreign":
            continue
        if one["session"]["phase"] == "ended":
            age = ageText(registryEpoch(one["session"]["stateAt"]), nowEpoch())
            one = dict(one, look=DIM, tail="ended just now" if age in ("", "0m") else "ended %s ago" % age)
        rows.append(one)
    return rows


## The older pages of `--manager-session-closed-list`: their read, and the key what they brought is kept under.
OLDER_READ = "older:closed-sessions"
OLDER_OF = "closed-older"
## The operation sets it: a page is that many lines of the closed index, and a session closed twice has two of them in one row.
CLOSED_PAGE_LINES = 40


## Whether that page came back full. Each line of the index stands in its session's row as a run of no member and no workspace.
def closedPageFull(rows):
    pageLines = (run for one in rows for run in one["session"]["runs"] if run["member"] == "-" and run["workspace"] == "-" and run["spawn"] == run["session"])
    ## the rest is not counted once the page is full
    return len(list(zip(range(CLOSED_PAGE_LINES), pageLines))) == CLOSED_PAGE_LINES


## The words the read of the older pages adds: the number of the next page, the newest one being 0.
def closedOlderWords(state):
    return [str(state.rows.get(OLDER_OF, {"page": 0})["page"] + 1)]


## The closed window and under it the older pages read so far, each session once, the newer row winning; None until the window answers.
def closedHeld(state):
    held = state.rows.get(CLOSED_OF)
    older = state.rows.get(OLDER_OF)
    answer = state.plans.get(OLDER_READ)
    ## a failed answer stays where it is: the row says so until it is asked again
    if answer is not None and answer["error"]:
        answer = None
    if held is None or (older is None and answer is None):
        return held
    heldIds = set(one["id"] for one in held)
    ## KEPT FROM THE LAST TIME: a session the window has moved past stays, since no older page read so far holds it.
    below = [one for one in (older["rows"] if older else ()) if one["id"] not in heldIds]
    page, full = (older["page"], older["full"]) if older else (0, False)
    if answer is not None:
        del state.plans[OLDER_READ]
        heldIds.update(one["id"] for one in below)
        came = [one for one in answer["rows"] if one["id"] not in heldIds]
        below += came
        page, full = page + 1, closedPageFull(answer["rows"])
        ## the selection keeps its place: on the row of the older sessions it takes the first that came, not the row's new place
        cursor = state.cursors.get(levelKey(pluginPath("activity") + ["closed-sessions"]))
        if came and cursor and cursor["key"] == "older:older":
            cursor["key"] = None
    state.rows[OLDER_OF] = {"page": page, "full": full, "rows": held + below}
    return held + below


## The read of one closed session that a link leads to and no page read so far holds; its id is kept under the same key as its rows.
WANTED_READ = "wanted:closed-sessions"
WANTED_OF = "closed-wanted"


def closedWantedWords(state):
    return [state.rows.get(WANTED_OF, "-")]


## The sessions that are closed: every one the list gave a phase other than `active`.
def closedSessionRows(state, path):
    ## THE LIVE LIST STANDS IN UNTIL THE WINDOW ANSWERS: it carries closed sessions too, shown rather than nothing.
    held = closedHeld(state)
    window = held is not None
    if not window:
        held = state.rows.get(SESSIONS_OF)
    if held is None:
        return None
    if window and WANTED_READ in state.plans:
        wantedRow = next((one for one in state.plans.pop(WANTED_READ)["rows"] if one["session"]["phase"] != "active"), None)
        if wantedRow is None:
            tell(state, "Closed Sessions", "This rig holds no closed session %s." % state.rows[WANTED_OF])
        else:
            if all(one["id"] != wantedRow["id"] for one in held):
                state.rows[OLDER_OF] = dict(state.rows.get(OLDER_OF) or {"page": 0, "full": closedPageFull(held)}, rows=held + [wantedRow])
                held = state.rows[OLDER_OF]["rows"]
            state.cursors.setdefault(levelKey(pluginPath("activity") + ["closed-sessions"]), {"index": 0, "top": 0})["key"] = rowKey(wantedRow)
    ## `Closed Sessions` is the sessions this console has seen closed: another host's, `unknown-foreign`, is never one of them.
    rows = [one for one in held if one["session"]["phase"] != "active" and one["session"]["state"] != "unknown-foreign"]
    older = state.rows.get(OLDER_OF)
    if window and (older["full"] if older else closedPageFull(held)):
        rows.append(newRow("older", "Reading older sessions…" if OLDER_READ in state.forced or OLDER_READ in state.reading.values()
                           else "Not read — Enter asks again" if OLDER_READ in state.plans else "Older sessions…", "older"))
    return rows


## Enter on the last row of `Closed Sessions`: the next page is asked for, once while it is being read.
def askOlder(state, row):
    if OLDER_READ not in state.forced and OLDER_READ not in state.reading.values():
        state.plans.pop(OLDER_READ, None)
        state.forced.add(OLDER_READ)
    return ""


ACTION_HANDLERS["older"] = askOlder


## The sessions whose tokens are known, the ones that ate most first; those with equal tokens keep the order of the list.
def topTokenRows(state, path):
    held = state.rows.get(SESSIONS_OF)
    if held is None:
        return None
    ## a total ends `+` where some runs are not counted in
    return sorted((one for one in held if one["session"].get("tokens", "").rstrip("+").isdigit()),
                  key=lambda one: -int(one["session"]["tokens"].rstrip("+")))


## The agents of every session that `keep` accepts.
def agentRows(state, keep, held=None):
    if held is None:
        held = state.rows.get(SESSIONS_OF)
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


## Agents not closed and not in a Wait, so no run is in two lists.
def activeAgentRows(state, path):
    return agentRows(state, lambda run: run["state"] not in RUN_CLOSED_STATES and run["activity"] != "waiting")


def waitingAgentRows(state, path):
    return agentRows(state, lambda run: run["activity"] == "waiting")


def closedAgentRows(state, path):
    ## THE LIVE LIST STANDS IN UNTIL THE WINDOW ANSWERS, as it does for the sessions it holds.
    held = closedHeld(state)
    if held is None:
        held = state.rows.get(SESSIONS_OF)
    return None if held is None else agentRows(state, lambda run: run["state"] in RUN_CLOSED_STATES, held)


## The runs that failed, of the live list and then of the closed window. A session just closed is in both, and its runs show once.
def failedAgentRows(state, path):
    if state.rows.get(SESSIONS_OF) is None:
        return None
    failedRows = {}
    for held in (state.rows.get(SESSIONS_OF), closedHeld(state) or ()):
        for one in agentRows(state, lambda run: run["state"] == "failed", held):
            failedRows.setdefault(one["id"], one)
    return list(failedRows.values())


## The agents of the session at that level; None until its list is read.
def participantRows(state, path):
    ## Only the level above is looked in, so this list never depends on another screen's read.
    found = None
    for one in listedRows(state, path[:-1]) or ():
        if one["id"] == path[-1] and one.get("session"):
            found = one
            break
    ## A path that jumps in takes the session from one level higher, or from the screen's store.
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

## The items of a participant folder; the check list id ends `.md` so markdownShown renders it.
PARTICIPANT_ITEMS = (("checklist.md", "CheckList", "checklist", False), ("transcript", "Transcript", "transcript", False),
                     ("permissions", "Permissions", "grants", True))


## ---- the plugin: `Activity` ----

## The lists of `Activity`: id, label, rows function.
ACTIVITY_SESSION_LISTS = (
    ("active-sessions", "Active Sessions", "activeSessionRows"),
    ("closed-sessions", "Closed Sessions", "closedSessionRows"),
    ("top-tokens", "Top Tokens", "topTokenRows"),
)
ACTIVITY_AGENT_LISTS = (
    ("active-agents", "Active Agents", "activeAgentRows"),
    ("waiting-agents", "Waiting Agents", "waitingAgentRows"),
    ("failed-agents", "Failed Agents", "failedAgentRows"),
    ("closed-agents", "Closed Agents", "closedAgentRows"),
)
## A participant's reads; its grants are those of its member in its session only.
PARTICIPANT_READS = {
    "checklist": {"operation": ["--manager-session-checklist-read", "--session-id", "{session}", "{member}"], "participant": True},
    "transcript": {"operation": ["--manager-session-read", "--session-id", "{run}", "--run"], "rows": "session-read", "participant": True},
    "transcript-feed": {"operation": ["--manager-session-transcript-read", "--session-id", "{run}", "--run"],
                        "log": ["--log"], "rows": "transcript", "participant": True},
    "permissions": {"operation": ["--list-permissions", "--member", "{member}", "--session-id", "{session}"], "rows": "session-grants"},
}


## Declares into `tree` what a level of participants and their folders hold.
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


## The plugin's levels; a function so its loop names stay out of the namespace every part shares.
def activityTree():
    tree = {"rows": {"activity": tuple((name, label, "sessions", True) for name, label, function in ACTIVITY_SESSION_LISTS)
                     + tuple((name, label, "agents", True) for name, label, function in ACTIVITY_AGENT_LISTS)},
            "summaries": {"activity": {"lines": "activitySummary", "counted": ("running", "waiting", "ready", "unclosed")}},
            "focus": {}, "derived": {},
            "reads": {
                ## Live blocks only, never a closed session's store.
                "list:activity": {"operation": ["--manager-session-active-list"], "rows": "sessions", "kind": "sessions", "always": True},
                ## The closed window of the append-only index, kept beside the live rows.
                "list:activity/closed-sessions": {"operation": ["--manager-session-closed-list"], "rows": "closed-sessions", "kind": "closed-sessions",
                                              ## a page of an append-only index changes when a session closes: it is made once and held
                                              "period": 300},
                ## The next older page, asked by Enter on its row alone: `demand`, since `once` would still read every next page as its number changes.
                OLDER_READ: {"operation": ["--manager-session-closed-list", "--page"], "extra": "closedOlderWords", "rows": OLDER_OF,
                             "kind": "older", "demand": True},
                WANTED_READ: {"operation": ["--manager-session-read", "--session-id"], "extra": "closedWantedWords", "rows": WANTED_OF,
                              "kind": "wanted", "demand": True},
                ## Kill plans are read when the confirmation opens, never on the period.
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
        ## Closed lists read the closed window; the rest read the live blocks, `Top Tokens` among them.
        if name in ("closed-sessions",):
            tree["reads"]["list:" + level] = {"operation": ["--manager-session-closed-list"], "rows": "closed-sessions", "kind": "closed-sessions",
                                              "also": (OLDER_READ, WANTED_READ)}
        else:
            tree["reads"]["list:" + level] = {"from": "list:activity"}
        tree["reads"]["view:%s:record" % level] = {"operation": ["--manager-session-read", "--session-id", "{id}"], "rows": "session-read", "needs": "session"}
        tree["derived"][level + "/*"] = "participantRows"
        tree["reads"]["list:%s/*" % level] = tree["reads"]["list:" + level]
        activityParticipants(tree, level + "/*")
    for name, label, function in ACTIVITY_AGENT_LISTS:
        level = "activity/" + name
        tree["agents"].append(level)
        tree["derived"][level] = function
        tree["summaries"][level] = {"lines": "agentsSummary"}
        if name in ("failed-agents", "closed-agents"):
            tree["reads"]["list:" + level] = {"from": "list:activity/closed-sessions"}
        else:
            tree["reads"]["list:" + level] = {"from": "list:activity"}
        activityParticipants(tree, level)
    return tree


## Where the one line the root's pane prints stands: what `--manager-session-summary` answered, kept as the numbers of that page.
ACTIVITY_STATE_OF = "activity:state"

## What each session state means, for the Activity root pane.
SESSION_STATE_WORDS = (
    ("starting", "the tooling is starting it and its agent has not run yet"),
    ("ready", "it is started and waiting for watched input to continue"),
    ("running", "an agent is working in it now"),
    ("busy", "a live agent is waiting on a busy provider"),
    ("waiting", "it is waiting on a person or an answer"),
    ("paused", "a pause is holding it"),
    ("awaiting-review", "a run handed back and waits for its verdict"),
    ("unclosed", "a run has an open record but no live process"),
    ("unknown-foreign", "another host has its open record"),
    ("failed", "every run of it died on its start"),
    ("finished", "its runs have ended"),
)


## The root's summary: its subsections, then what is alive now; history is not counted.
def activitySummary(state, path, row, form):
    rows = [[label, FOLDER_WORDS.get(folderId, "-")] for folderId, label, kind, dive in fixedRowsShown(state, path)]
    held = [one for one in state.rows.get(SESSIONS_OF) or () if one.get("session") and one["session"]["phase"] == "active"]
    agents = [run for one in held for run in one["session"]["runs"]]
    running = len([run for run in agents if run.get("live") == "running"])
    waiting = len([run for run in agents if run["state"] in ("waiting", "ready")])
    looks = [[None, None] for one in rows]
    if held or running or waiting:
        rows += [["STATE", ""],
                 ["Open sessions", "%d" % len(held)],
                 ["Agents", "%d running, %d waiting" % (running, waiting)],
                 ["Newest session", held[0]["label"] if held else "-"]]
        looks += [[BOLD, None], [None, None], [None, None], [None, None]]
    lines = tableSummaryLines(state, ("FOLDER", "WHAT"), rows, ("key", "text"), looks=looks)
    lines += headingLines("Session states")
    lines += factLines([(word, what, stateLook(word)) for word, what in SESSION_STATE_WORDS], state.viewWidth - 1)
    return lines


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
        {"name": "older", "keys": ("ENTER",), "status": "Older", "views": ("activity/closed-sessions",), "for": "older sessions",
         "on": ("activity/closed-sessions:older",), "only": True, "does": ("action", "older")},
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
        activityMode(name="mode", keys=("v",), menu=("view", 4), label="Ne~x~t mode of the view", after="colours",
                     **{"for": "a transcript or a Markdown text", "with": (("markdown", "on"), ("markdown", "help")), "does": ("mode", "")}),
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


def sessionsLevels(readKey, level, text):
    return {SESSIONS_OF: parseSessionRows(text)}


ROW_FORMS["sessions"] = {"parse": sessionsLevels}


## The closed window uses the live row form under its own key.
def closedSessionsLevels(readKey, level, text):
    return {CLOSED_OF: parseSessionRows(text)}


ROW_FORMS["closed-sessions"] = {"parse": closedSessionsLevels}
## An older page is no level of its own: it is kept as an answer, and closedHeld takes it in.
PLAN_FORMS[OLDER_OF] = formRow(OLDER_OF, parseSessionRows, "always")
PLAN_FORMS[WANTED_OF] = formRow(WANTED_OF, parseSessionRows, "always")
