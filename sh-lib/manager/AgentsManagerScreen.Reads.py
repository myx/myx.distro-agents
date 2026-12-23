##
## AgentsManagerScreen.Reads.py -- the reads through the operations of the tooling, and their reader.
## A part of the manager screen (LocalManagerScreen.py of `myx.distro-.local`): that file executes it, in its own namespace and in the
## order of its PARTS, and it is never run by itself. The part is plain text of the screen, moved whole.
##

## ---- reading through operations ----

## The words of one read; the fill of one session's level is unfiltered, so that session stays whatever its state.
def readWords(entry, state, values, filtered=True):
    words = list(values.get("_operation") or entry["operation"])
    if state.activeOnly and filtered:
        words.extend(entry.get("active", ()))
    if rawShown(state):
        words.extend(entry.get("log", ()))
    ## the words a feature's own switch adds: the name of its function in this namespace, asked of the state
    if entry.get("extra"):
        words.extend(globals()[entry["extra"]](state))
    ## A placeholder with no value takes its option with it: a dangling option is refused by the tooling.
    kept = []
    index = 0
    while index < len(words):
        word = words[index]
        if word.startswith("{") and word.endswith("}") and not values.get(word[1:-1]):
            index += 1
            continue
        if word.startswith("--") and index + 1 < len(words) and words[index + 1].startswith("{") and words[index + 1].endswith("}") \
                and not values.get(words[index + 1][1:-1]):
            index += 2
            continue
        kept.append(word)
        index += 1
    words = kept
    return [word.replace("{id}", values.get("id", "")).replace("{level}", values.get("level", "")).replace("{parent}", values.get("parent", ""))
            .replace("{session}", values.get("session", "")).replace("{member}", values.get("member", "")).replace("{run}", values.get("run", ""))
            .replace("{routine}", values.get("routine", ""))
            for word in words]


## {level}, {parent}, and for a participant's folder {session}, {member} and {run} (participantValues).
def pathValues(path, state=None):
    values = {"level": path[-1] if path else "", "parent": path[-2] if len(path) > 1 else ""}
    if state is not None:
        values.update(participantValues(state, path))
    return values


## The READS entry of a key, or nothing; a row's own read is `<entry>|<row id>`.
def readEntry(key):
    return READS.get(key) or READS.get(key.partition("|")[0]) or {}


## The read that fills a level's list, (key, entry) or None; `from` points at another level's read.
def listReadOf(path):
    ## The level's own key first, then its pattern: only an id among levels stands as `*`.
    key = "list:" + levelKey(path)
    entry = READS.get(key) or READS.get("list:" + levelPattern(path))
    if entry and entry.get("from"):
        key = entry["from"]
        entry = READS.get(key)
    return (key, entry) if entry else None


## The on-demand read asked for now: the shown list's, else the selected folder's, or None.
def demandRead(state):
    shown = listReadOf(state.path)
    if shown and shown[1].get("demand"):
        return shown
    row = selectedRow(state)
    opened = listReadOf(state.path + [row["id"]]) if row is not None and row["dive"] and row["kind"] != "up" else None
    return opened if opened and opened[1].get("demand") else None


## The reads of what the left window shows, its facts and its lines: (kind, key, words).
@onShownLevel
def shownReads(state):
    wanted = []
    row = selectedRow(state)
    values = pathValues(state.path, state)
    for part in VIEW_PARTS:
        entry = viewReadOf(state, row, part)
        if entry and (part != "feed" or modeOf(state)["feed"]):
            values["id"] = row["id"]
            values["routine"] = (row.get("routine") or {}).get("selector", "")
            wanted.append((part, part + ":" + viewKeyOf(state), readWords(entry, state, values)))
    return wanted


## The row the left window shows, and its entry in READS for that part of it, or nothing.
@onShownLevel
def shownRead(state, part):
    row = selectedRow(state)
    return row, viewReadOf(state, row, part) or {}


## What the screen asks for now, (kind, key, words): the shown list, `always` and `count` reads, row views, dialog offers.
def wantedReads(state, focus=True):
    wanted = []
    pattern = levelPattern(state.path)
    values = pathValues(state.path, state)
    shown = listReadOf(state.path)
    if shown:
        own = shown[0] == "list:" + levelKey(state.path)
        ## A level standing on another's read asks in that read's words, so one source is not read once per level.
        stands = not own and bool((READS.get("list:" + levelKey(state.path)) or {}).get("from"))
        wanted.append((shown[1].get("kind", "list"), shown[0], readWords(shown[1], state, {} if stands else values, own)))
        for also in (READS.get("list:" + pattern) or {}).get("also", ()):
            wanted.append((READS[also].get("kind", "also"), also, readWords(READS[also], state, {})))
    elif not state.path:
        ## The root asks the list of the section it stands on while the left window shows it (`peek`).
        row = selectedRow(state)
        peeked = READS.get("list:" + row["id"]) if row is not None and row["kind"] == "section" else None
        if peeked and peeked.get("peek"):
            wanted.append((peeked.get("kind", "list"), "list:" + row["id"], readWords(peeked, state, {})))
    ## What is shown is what is read: no other level's list or count is asked here.
    for key in sorted(READS):
        entry = READS[key]
        if entry and entry.get("always") and not (shown and shown[0] == key):
            wanted.append((entry.get("kind", "list"), key, readWords(entry, state, {})))
        if entry and entry.get("count"):
            ## the count of a list: its operation with --count, which prints only the number, read whatever is shown; kept as the counter of that name
            wanted.append(("count", "count:" + entry["count"], readWords(dict(entry, operation=list(entry["operation"]) + ["--count"]), state, {}, False)))
    wanted.extend(shownReads(state))
    ## every row of the level shown that carries what such a read needs is read by its id
    each = READS.get("each:" + pattern)
    for row in (listedRows(state, state.path) or ()) if each else ():
        if row.get(each["needs"]):
            wanted.append((each.get("kind", "list"), "each:%s|%s" % (pattern, row["id"]),
                           readWords(each, state, {"id": row["id"]}, False)))
    ## what the open dialog offers, and the folder the selection stands on, each key once: kept as a set, never re-scanned
    askedKeys = set(wantedKey for kind, wantedKey, words in wanted)
    for key, values in dialogReads(state):
        if key not in askedKeys:
            askedKeys.add(key)
            wanted.append((READS[key].get("kind", "list"), key, readWords(READS[key], state, values, False)))
    for read in focusReads(state) if focus else ():
        if read[1] not in askedKeys:
            askedKeys.add(read[1])
            wanted.append(read)
    return wanted


## The selected folder's own reads, kind `focus`, one at a time, so the left window shows it from real rows.
def focusReads(state):
    row = selectedRow(state)
    if row is None or not row["dive"] or row["kind"] == "up":
        return []
    path = state.path + [row["id"]]
    opened = listReadOf(path)
    if not opened:
        return []
    wanted = [(opened[1].get("kind", "focus"), opened[0],
               readWords(opened[1], state, pathValues(path, state), opened[0] == "list:" + levelKey(path)))]
    pattern = levelPattern(path)
    for also in (READS.get("list:" + pattern) or {}).get("also", ()):
        wanted.append((READS[also].get("kind", "focus"), also, readWords(READS[also], state, {})))
    each = READS.get("each:" + pattern)
    for held in (listedRows(state, path) or ()) if each else ():
        if held.get(each["needs"]):
            wanted.append((each.get("kind", "focus"), "each:%s|%s" % (pattern, held["id"]),
                           readWords(each, state, {"id": held["id"]}, False)))
    return wanted


## Keys wanted for the focus alone: they wait until the selection rests (restLeft).
def focusOnly(state):
    return (set(key for kind, key, words in focusReads(state))
            - set(key for kind, key, words in wantedReads(state, False)))


## A dialog's `list:<plugin>` is that plugin's level wherever it stands; other keys are as written.
def dialogReadKey(key):
    kind, colon, rest = key.partition(":")
    level = pluginLevel(rest) if kind == "list" and colon else None
    return kind + colon + level if level else key


## The open dialog's reads and their values; `{kind}` names the entry of the dialog's target.
def dialogReads(state):
    if state.dialog is None:
        return []
    target = state.dialog["about"].get("target") or {}
    reads = []
    for name in DIALOGS[state.dialog["name"]].get("reads", ()):
        key = dialogReadKey(name.replace("{kind}", target.get("kind", "")))
        if READS.get(key):
            reads.append((key, {"id": target.get("id", ""), "level": target.get("level", ""), "_operation": target.get("read")} if "{kind}" in name else {}))
    return reads


## The left pane's `view` or `feed` read for a row, or None where the row cannot be asked for it.
def viewReadOf(state, row, part):
    if row is None or row["kind"] == "up":
        return None
    entry = READS.get(part + ":" + levelPattern(state.path) + ":" + row["kind"])
    if not entry or (entry.get("needs") and not row.get(entry["needs"])):
        return None
    if entry.get("participant") and not participantValues(state, state.path):
        ## the read of a participant's own, in the folder of one that is no longer in its session's list
        return None
    if row.get("run") and row["run"]["spawn"] == "-":
        return None
    if row.get("member") and row["member"]["setUp"] == "not-present":
        return None
    return entry


## A `seldom` read that is not the shown list: read at start and not asked again.
def seldomNow(state, key):
    return bool((READS.get(key) or {}).get("seldom")) and key != (listReadOf(state.path) or ("",))[0]


## Forces what is shown to be read at the next turn; with `standToo`, what it stands on too.
def readNow(state, standToo=False):
    shown = listReadOf(state.path)
    for kind, key, words in wantedReads(state):
        ## A LIST THE LEVEL ONLY STANDS ON IS NOT WHAT CHANGED: its own page reads it and holds it for its period.
        if shown and key == shown[0] and shown[0] != "list:" + levelKey(state.path) and not standToo:
            continue
        ## A `once` read is not forced again in the same words.
        if (READS.get(key) or {}).get("once") and state.answered.get(key) and (state.started.get(key) or {}).get("words") == words:
            continue
        ## A read answered in these words is not forced again, except after an action (standToo).
        answered = state.answered.get(key) or (key in state.levelsOf and (state.started.get(key) or {}).get("words") == words)
        if answered and (state.started.get(key) or {}).get("words") == words and not standToo:
            continue
        ## On-demand reads are asked by their own command, and seldom ones only while shown.
        if not (READS.get(key) or {}).get("demand") and not seldomNow(state, key):
            ## A level standing on another's read forces that read: the alias key starts nothing.
            state.forced.add((READS.get(key) or {}).get("from") or key)
    ## a read that decides what stands in the list at all is asked again at each of these: what the user changed, or the refresh, may have changed it
    for key, entry in READS.items():
        if entry and entry.get("recheck"):
            state.forced.add(key)


## Seconds the selection must still rest before the reads of its item start; 0 where it has rested or none are due.
def restLeft(state, now):
    return restOf(state, now, bool(focusOnly(state)))


@onShownLevel
def restOf(state, now, focused):
    selected = viewKeyOf(state)
    if selected != state.restKey:
        state.restKey = selected
        state.restSince = now
        ## the selection has come to this item anew: the reads of its focus are due again
        state.focusSeen = None
    row = selectedRow(state)
    if not focused and all(viewReadOf(state, row, part) is None for part in VIEW_PARTS):
        return 0.0
    return max(0.0, REST_SECONDS - (now - state.restSince))


## Seconds to wait for a key: short while reading or until the item's reads are due, long on an idle screen.
WAITING_TURN_SECONDS = 0.125


def keyWait(state, now):
    left = restLeft(state, now)
    if left > 0:
        return min(TURN_SECONDS, left + 0.005)
    if state.reading or state.calls:
        return WAITING_TURN_SECONDS
    if now - state.movedAt >= IDLE_QUIET_SECONDS:
        return IDLE_TURN_SECONDS
    return TURN_SECONDS


## Starts each due read whose kind is free; reads of one item and of a focused folder wait until the selection rests.
def startDueReads(state, reader, now):
    focused = focusOnly(state)
    resting = restOf(state, now, bool(focused)) > 0
    came = state.restKey != state.focusSeen
    held = False
    for kind, key, words in wantedReads(state):
        if reader.busy(kind) or (resting and (kind in VIEW_PARTS or key in focused)):
            held = held or key in focused
            continue
        last = state.started.get(key)
        ## A `once` read is never due by its period, nor a seldom one unless shown.
        once = readEntry(key).get("once") or seldomNow(state, key) or (key in focused and not came)
        ## the period runs from the end of the last read, three times its length where that is longer: a slow read never runs back to back
        took = last["ended"] - last["at"] if last and "ended" in last else 0.0
        ## A read's own `period` wins over the screen's.
        declared = (readEntry(key) or {}).get("period")
        aged = now - last.get("ended", last["at"]) >= (declared if declared else max(REFRESH_SECONDS, 3 * took)) and not once if last else False
        due = key in state.forced or (not (READS.get(key) or {}).get("demand") and (last is None or last["words"] != words or aged))
        ## A list is asked again when its period passes; an item's read may share an answer to the same words.
        shared = state.answersByWords.get(tuple(words))
        ## A shared answer serves only while fresh: it serves a repeated ask, never a refresh.
        if due and key not in state.forced and key.startswith(("view:", "feed:", "acts:", "fact:")) and shared is not None and not aged:
            if key not in state.answered:
                applyResult(state, dict(shared, key=key))
            continue
        if due and reader.start(kind, key, words):
            state.started[key] = {"at": now, "words": words}
            state.forced.discard(key)
    if not resting and not held:
        state.focusSeen = state.restKey


## Starts waiting actions, one of a kind at a time; a request waiting for an answer runs as `escalation`.
def startCalls(state, reader):
    for call in list(state.calls):
        kind = call.get("kind", "action")
        if reader.busy(kind):
            continue
        state.calls.remove(call)
        reader.start(kind, call["key"], call["words"], call["input"])
    ## the operation of the big output dialog: started once, and asked to stop where it was
    follow = state.follow
    if follow is not None and not follow["started"]:
        follow["started"] = reader.follow("follow", follow["key"], follow["words"], follow.get("input"))
    if follow is not None and follow["stop"] == "asked":
        follow["stop"] = "sent" if reader.signal("follow", signal.SIGTERM) else None
    ## the request left pending (the dialog of a request that waits): the tooling call takes SIGUSR1 as that
    if follow is not None and follow["stop"] == "enqueue":
        follow["stop"] = "sent" if reader.signal("follow", signal.SIGUSR1) else None


## A failed call's line: its first ERROR line, else its first line.
def firstErrorLine(errorText, outputText, status):
    lines = [line.strip() for line in errorText.splitlines() if line.strip()]
    for line in lines:
        if "ERROR" in line:
            return line
    lines.extend(line.strip() for line in outputText.splitlines() if line.strip())
    if lines:
        return lines[0]
    return "ended with status %d and wrote nothing" % status


## A failed call's box: the operation, then every error line it wrote.
def failureLines(result):
    said = [line.strip() for line in result.get("said", "").splitlines() if line.strip()]
    return [("operation", " ".join(result["words"]))] + (said or [result["error"]])


## Whether a form's answer counts now: always, or only while a dialog that reads is open.
def formApplies(formFacts, state):
    return formFacts["applies"] == "always" or (state.dialog is not None and state.dialog["name"] in READING_DIALOGS)


## Takes one ended call into the state; a failed read keeps the last rows and is shown once while it fails the same way.
def applyResult(state, result):
    key = result["key"]
    if result.get("status") == 0 and not key.startswith("action:"):
        state.answersByWords[tuple(result["words"])] = dict(result, at=nowEpoch())
    if key.startswith("action:"):
        applyCall(state, result)
        return
    if key.startswith("follow:"):
        followResult(state, result)
        return
    wantedNow = dict((wantedKey, words) for kind, wantedKey, words in wantedReads(state))
    if key.partition(":")[0] in VIEW_PARTS and key not in wantedNow:
        return
    ## An answer asked in these words is taken even where the selection has since moved on.
    startedWords = (state.started.get(key) or {}).get("words")
    if key in wantedNow and wantedNow[key] != result["words"] and result["words"] != startedWords:
        state.forced.add(key)
        return
    if key.startswith("plan:"):
        ## A kill plan's result is for its confirmation, which says what failed; no box.
        state.plans[key] = {"words": result["words"], "rows": parseKillRows(result["text"]),
                            "error": result["error"] if result["status"] != 0 else ""}
        return
    if (READS.get(key) or {}).get("demand"):
        ## when what is read on demand alone last answered: its folder says it
        state.ran[key] = state.clock
        if state.noticeOf == key:
            ## what was asked for on demand has answered: the status line no longer says it was asked
            state.notice = ""
            state.noticeOf = None
    if readEntry(key).get("rows") == "credential-read":
        ## a credential whole is its form's own: held while that form is open, and dropped where it is not
        if state.dialog is not None and state.dialog["name"] == CREDENTIAL_DIALOG:
            state.plans[key] = {"words": result["words"], "value": result["text"].rstrip("\n"),
                                "error": result["error"] if result["status"] != 0 else ""}
        return
    if readEntry(key).get("rows") in PLAN_FORMS:
        ## An app feature's form read, kept by that feature's own rule of when it applies (formApplies).
        planRow = PLAN_FORMS[readEntry(key)["rows"]]
        if formApplies(planRow, state):
            state.plans[key] = {"words": result["words"], "rows": planRow["parse"](result["text"]),
                                "error": result["error"] if result["status"] != 0 else ""}
        return
    if result["status"] != 0:
        ## a box says it once: a read that fails again in the same words is marked as old, no more
        if state.failed.get(key) != result["error"]:
            tell(state, "A read failed", failureLines(result))
        state.failed[key] = result["error"]
        return
    if state.failed.pop(key, None) is not None and state.noticeOf == key:
        state.notice = ""
        state.noticeOf = None
    if key.startswith("list:"):
        entry = READS.get(key) or READS.get("list:" + levelPattern(key[len("list:"):].split("/"))) or {}
        levels = parseLevels(key, entry.get("rows"), result["text"])
        for gone in state.levelsOf.pop(key, ()):
            state.rows.pop(gone, None)
        state.rows.update(levels)
        state.levelsOf[key] = list(levels)
        if entry.get("active") and all(word in result["words"] for word in entry["active"]):
            state.activeOf[key[len("list:"):]] = set(row["id"] for row in levels.get(key[len("list:"):], ()))
        state.counters.update(readCounters(entry.get("rows"), result["text"]))
    elif key.startswith("count:"):
        ## a read that counts: the number it printed is the counter of its name; what it printed, if it is no number, leaves the counter as it was
        if result["text"].strip().isdigit():
            state.counters[key[len("count:"):]] = result["text"].strip()
    else:
        state.answered[key] = True
        row, entry = shownRead(state, key[:4])
        if entry.get("rows") == "session-read":
            state.view["info"] = parseSessionRead(result["text"])
        elif entry.get("rows") in VIEW_FORMS:
            viewRow = VIEW_FORMS[entry.get("rows")]
            if formApplies(viewRow, state):
                state.view[viewRow["fills"]] = viewRow["parse"](result["text"])
        elif entry.get("rows") == "member-read":
            state.view["info"] = parseMemberRead(result["text"])
        elif entry.get("rows") == "place-read":
            state.view["info"] = parsePlaceRead(result["text"])
        elif entry.get("rows") == "routine-frontmatter":
            state.view["front"] = parseRoutineFrontmatter(result["text"])
        elif entry.get("rows") == "routine-history":
            state.view["info"] = parseRoutineHistory(result["text"])
        elif entry.get("rows") == "subsystem-read":
            state.view["info"] = parseSubsystemRead(result["text"])
        elif entry.get("rows") == "transcript":
            state.view["feed"] = parseTranscriptRead(result["text"])
            buildFeed(state, row)
        else:
            ## A text shown as it is or as Markdown, set out at once so an answered pane is not left empty.
            state.view["text"] = result["text"]
            viewText(state, row)


## The one part that calls the tooling: one process of a kind, output in files, own session; an action outlives the screen.
class OperationReader:
    ## The kinds of call that act, and so run on when the screen ends.
    LASTING = ("action",)

    def __init__(self, toolsCommand, workspace=""):
        self.toolsCommand = list(toolsCommand)
        self.workspace = workspace
        self.running = {}
        self.ended = []

    ## A call's files go to the workspace's .local/agents/scratch, never the system temp; None where there is none.
    def scratch(self):
        root = self.workspace or os.environ.get("MMDAPP", "")
        if not root or not os.path.isdir(root):
            return None
        folder = os.path.join(root, ".local", "agents", "scratch")
        try:
            os.makedirs(folder, exist_ok=True)
        except OSError:
            return None
        return folder

    def busy(self, kind):
        return kind in self.running

    def runningKeys(self):
        return dict((kind, call["key"]) for kind, call in self.running.items())

    def start(self, kind, key, words, inputText=None):
        ## One question once: a call already running in the same words serves every key. Every call passes here.
        for other in self.running.values():
            if list(other.get("words") or ()) == list(words):
                return False
        if kind in self.running:
            return False
        folder = self.scratch()
        if folder is None:
            self.ended.append({"kind": kind, "key": key, "words": list(words), "status": 127, "text": "", "said": "",
                               "error": "could not be started: no workspace to keep its output in (.local/agents/scratch)"})
            return True
        outputFile = tempfile.TemporaryFile(dir=folder)
        errorFile = tempfile.TemporaryFile(dir=folder)
        inputFile = None
        if inputText is not None:
            ## what was typed goes to the operation on its standard input, never as a word of its command
            inputFile = tempfile.TemporaryFile(dir=folder)
            inputFile.write(inputText.encode("utf-8", "replace"))
            inputFile.flush()
            inputFile.seek(0)
        ## The team data root is named for the operations that read the vault: without it they find no data.
        childEnv = dict(os.environ)
        ## Only for those: set for every call it moves the store the session list reads.
        vaultOp = any(word in ("epic-list", "epic-read", "vault-item-list", "vault-item-read", "get-vault-item", "teamdata-read", "board-item-list") for word in words)
        if vaultOp and not childEnv.get("MDAT_DATA_ROOT"):
            dataRoot = self.workspace or os.environ.get("MMDAPP", "")
            if dataRoot:
                childEnv["MDAT_DATA_ROOT"] = os.path.join(dataRoot, ".local", "agents", "team-data-root")
        try:
            process = subprocess.Popen(self.toolsCommand + list(words), env=childEnv,
                                       stdin=subprocess.DEVNULL if inputFile is None else inputFile,
                                       stdout=outputFile, stderr=errorFile, start_new_session=True)
        except OSError as failure:
            outputFile.close()
            errorFile.close()
            self.ended.append({"kind": kind, "key": key, "words": list(words), "status": 127,
                               "text": "", "said": "", "error": "could not be started: %s" % failure})
            return True
        finally:
            if inputFile is not None:
                inputFile.close()
        self.running[kind] = {"key": key, "words": list(words), "process": process,
                              "output": outputFile, "error": errorFile}
        return True

    def collect(self):
        results = self.ended
        self.ended = []
        for kind in list(self.running):
            call = self.running[kind]
            if "pipe" in call:
                results.extend(self.followed(kind, call))
                continue
            status = call["process"].poll()
            if status is None:
                continue
            del self.running[kind]
            outputText = self.textOf(call["output"])
            errorText = self.textOf(call["error"])
            results.append({"kind": kind, "key": call["key"], "words": call["words"], "status": status,
                            "text": outputText, "said": errorText,
                            "error": firstErrorLine(errorText, outputText, status) if status != 0 else ""})
        return results

    ## A followed call: stdout and stderr in one pipe, taken at each turn, never waited for.
    def follow(self, kind, key, words, inputText=None):
        if kind in self.running:
            return False
        inputFile = None
        if inputText is not None:
            ## what was typed goes to the operation on its standard input, never as a word of its command; kept in a file of the workspace's scratch folder
            folder = self.scratch()
            if folder is None:
                self.ended.append({"kind": kind, "key": key, "words": list(words), "status": 127, "text": "", "said": "", "seconds": 0.0,
                                   "error": "could not be started: no workspace to keep its input in (.local/agents/scratch)"})
                return True
            inputFile = tempfile.TemporaryFile(dir=folder)
            inputFile.write(inputText.encode("utf-8", "replace"))
            inputFile.flush()
            inputFile.seek(0)
        try:
            process = subprocess.Popen(self.toolsCommand + list(words), stdin=subprocess.DEVNULL if inputFile is None else inputFile,
                                       stdout=subprocess.PIPE, stderr=subprocess.STDOUT, start_new_session=True)
        except OSError as failure:
            self.ended.append({"kind": kind, "key": key, "words": list(words), "status": 127, "text": "",
                               "said": "", "error": "could not be started: %s" % failure, "seconds": 0.0})
            return True
        finally:
            if inputFile is not None:
                inputFile.close()
        os.set_blocking(process.stdout.fileno(), False)
        self.running[kind] = {"key": key, "words": list(words), "process": process, "pipe": process.stdout,
                              "decoder": codecs.getincrementaldecoder("utf-8")("replace"), "since": time.time(),
                              "output": process.stdout, "error": None}
        return True

    ## The followed call's new output as `chunk`; at its end, the rest and its status and duration.
    def followed(self, kind, call):
        status = call["process"].poll()
        data = []
        for turn in range(16):
            try:
                piece = os.read(call["pipe"].fileno(), 65536)
            except BlockingIOError:
                break
            except OSError:
                piece = b""
            if not piece:
                break
            data.append(piece)
        text = call["decoder"].decode(b"".join(data), final=status is not None)
        results = [{"kind": kind, "key": call["key"], "words": call["words"], "chunk": text}] if text else []
        if status is not None:
            del self.running[kind]
            call["pipe"].close()
            results.append({"kind": kind, "key": call["key"], "words": call["words"], "status": status, "text": "",
                            "said": "", "error": "", "seconds": time.time() - call["since"]})
        return results

    ## A signal to a followed call that runs, to its whole group: the stop of the big output dialog.
    def signal(self, kind, number):
        call = self.running.get(kind)
        if call is None or "pipe" not in call:
            return False
        try:
            os.killpg(call["process"].pid, number)
        except OSError:
            return False
        return True

    def textOf(self, keptFile):
        keptFile.seek(0)
        text = keptFile.read().decode("utf-8", "replace")
        keptFile.close()
        return text

    ## The screen ends: reads are ended with it, actions run to their own end.
    def stop(self):
        for kind, call in self.running.items():
            if kind not in self.LASTING:
                try:
                    call["process"].terminate()
                    call["process"].wait(2)
                except subprocess.TimeoutExpired:
                    call["process"].kill()
                except OSError:
                    pass
            for kept in (call["output"], call["error"]):
                if kept is not None:
                    kept.close()
        self.running = {}
